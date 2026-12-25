# LLVM 23 后端与编译优化

自 `v0.0.4` 起，`cjcj` 将底层代码生成基础设施从 LLVM 15 全面升级至 **LLVM 23.1.8**（Opaque Pointers），并建立了面向长期维护的最小侵入式 **`llvm_passes`** 插件架构。配合自举前端与 Pure-Arena CHIR 中端，`cjcj` 提供了涵盖性能、体积、链接期优化、代码混淆、内存检测与差分验证的完整工具链能力。

---

## LLVM 23.1.8 最小侵入式架构

- **独立 `llvm_passes` 插件/归档**：仓颉专用的安全点放置（Safepoint Placement）、GC 状态点重写（`CJRewriteStatepoint`）、屏障降级、运行时内建降级（`CJRuntimeLowering`）、不可变类字段传播（`CJFinalFieldCSE`）与小端加载合并（`CJEndianLoadOpt`）等 Pass 全部独立封装在 `cjcj` 仓库的 `llvm_passes/` 中，对上游 LLVM 的 `PassBuilder.cpp` / `PassBuilderPipelines.cpp` / `PassRegistry.def` 保持零行侵入修改，并仅通过 `PassBuilder.h` 头文件访问器向 LTO 插件暴露 `ThinLTOImportSummary` / `LTOExportSummary` 摘要索引。
- **全面拥抱 LLVM 23 IR 与 GC 副作用建模**：适配 Opaque Pointers、`memory(...)` 枚举副作用属性与新版 `DbgRecord` 调试信息格式，同时保留完整 Obfuscator、Sanitizer 与 Debug Info 支持。仓颉 GC 读写与数组拷贝内建标记为 `willreturn` 以消除未使用的死引用读取（同时保护安全点根槽、`volatile cj.memset` 及循环内的弱引用读取不被 LICM 误外提），冷函数自动切换为紧凑型运行时屏障调用，AArch64（单条 `ldp`）与 X86-64（内存操作数直接比较）的 TLAB 分配快路径进一步缩短。
- **紧凑栈图与 ELF `SHF_LINK_ORDER` 元数据回收**：采用入口相对函数映射表（Entry-Relative Function Map）与跨函数共享叶栈图，托管函数强制保留帧指针并通过 MIR 帧对称性校验。自 `v0.0.7` 起，ELF 目标上的紧凑 V3 `cjmeta_funcmap3` 段改用关联宿主函数符号的 `SHF_LINK_ORDER` 替代无条件 `SHF_GNU_RETAIN`（并在 LLD 的 `--icf` 与 `-r` 可重定位部分链接中专门保护函数映射表依赖），使 `--gc-sections` 在裁剪未引用托管函数时可一并回收其对应的 `cjmeta_funcmap3`、`cjmeta_methodinfo` 与 `cjmeta_stackmap` 元数据段。

---

## 优化级别与 CHIR / LLVM 协同优化

| 选项 | 适用场景 | 行为说明 |
|---|---|---|
| `-O0` | 日常开发与 `cjdb` 调试 | 关闭大部分优化以获得最快编译速度与最精准的调试体验（也是差分测试的基准配置）；非增量原生构建默认采用自适应模块切分（最高 16 分片）以避免小包过度切分并加速大包并行生成。 |
| `-O1` | 轻量优化 | 启用基础 CHIR 与 LLVM 标量优化，以及非逃逸直接调用闭包的捕获参数提升（省去闭包环境类堆分配），兼顾编译时间与运行速度。 |
| `-O2` | **推荐生产默认** | 启用完整 CHIR + LLVM 双层部分逃逸分析（PEA）与栈分配、普通类与具体泛型类（如 `Box<Int64>`）CHIR SROA 标量化、不可变 `class` `let` 标量字段 `!cj.final` 跨调用 CSE 与循环外提、全局/局部去虚化与预特化 `TypeInfo`、`Option<Ref>` Niche 压缩、CHIR 尾递归消除、只读静态量优化、`std.binary` 大小端读取快路径内联与连续小端加载树合并（`CJEndianLoadOpt` + `llvm.bswap`）、`64×64→128` 单乘法宽乘降级、混合位宽 `Bool` 槽位提升、循环向量化、Caller-Locality 函数排序以及单调工作量自适应并行模块切分（最高 24 分片）。 |
| `-O3` | 极致计算吞吐 | 在 `-O2` 基础上采用更激进的内联、循环展开与向量化策略。 |
| `-Os` | 体积优先 | 启用 LLVM `optsize` 属性，优先缩减代码体积同时保持良好性能。 |
| `-Oz` | 极致体积裁剪 | 启用 LLVM `minsize` 属性；为保障托管栈图与异常展开不变量，`-Oz` 下自动禁用 machine outlining。 |

示例：

```bash
# 生产构建（推荐）
cjc -O2 main.cj -o app

# 体积敏感场景（如嵌入式或 Wasm32）
cjc -Oz main.cj -o app_small
```

---

## LTO 与 ThinLTO（含 WPD 全程序去虚化）

`cjcj` 支持基于 LLVM bitcode 的全程序链接期优化，并在 `v0.0.3` 起引入了面向封闭类层次的 **ThinLTO Whole-Program Devirtualization（WPD）** 可见性元数据，显著提升跨包虚调用的内联与去虚化比例；`v0.0.7` 进一步在 `LTOBackend` 中向 `PassBuilder` 插件无全局状态地传递每任务 `ThinLTOImportSummary` 与 `LTOExportSummary` 模块摘要索引。

### 常用 LTO 选项

| 选项 | 说明 |
|---|---|
| `--lto=thin` | 启用并行 ThinLTO（推荐，兼顾链接速度与跨模块优化收益）。 |
| `--lto=full` | 启用单模块 Full LTO（最大优化视野，链接耗时与内存占用更高）。 |
| `--experimental-wpd` | 启用全程序去虚化（Whole-Program Devirtualization），仅可与 `--experimental` 及 `--lto=thin` 组合使用。 |
| `--lto-staticlib-format=[bitcode\|native]` | 指定 LTO 场景下静态库的封装格式（`bitcode` 或 `native`），仅限 `--experimental` + `--lto` + `--output-type=staticlib` 且目标为 iOS 时使用。 |
| `--lto-keep-pkg-visibility=<...>` | 显式保留指定包的对外符号可见性，防止 WPD 或死代码裁剪移除动态反射/外部调用入口。 |

结合静态标准库可让标准库 bitcode 一同参与跨模块优化：

```bash
# 仅对用户代码启用 ThinLTO
cjc -O2 --lto=thin --dy-std main.cj -o app

# 用户代码 + 标准库一并参与 ThinLTO（最大跨包内联与 WPD 收益）
cjc -O2 --lto=thin --static-std main.cj -o app_static
```

> **平台支持提示**
>
> - Linux x64 / aarch64、Android 与 OpenHarmony 目标原生支持 `--lto=thin` / `--lto=full`。
> - iOS 目标（`aarch64-apple-ios`）的 `--output-type=dylib` / `staticlib` LTO 需要额外搭配 `--experimental`。
> - macOS 宿主目标（`*-apple-darwin`）当前不支持直接开启 `--lto`。

---

## 目标微架构调优：`--target-cpu`

通过 `--target-cpu=<cpu>` 可指示进程内与外部 `opt` / `llc` LLVM 23 后端统一针对特定处理器微架构启用对应的指令集（如 AVX2、AVX-512、NEON/SVE、Apple M 系列调度模型）与指令调度参数：

```bash
# 针对当前构建机本机 CPU 极致优化（仅限本机部署时使用）
cjc -O2 --target-cpu=native main.cj -o app_native

# 针对指定服务器微架构生成兼容二进制
cjc -O2 --target-cpu=x86-64-v3 main.cj -o app_v3

# ARM64 / Apple Silicon 示例
cjc -O2 --target-cpu=apple-m1 main.cj -o app_m1
```

---

## 代码混淆器（Obfuscator）

`cjcj` 在升级至 LLVM 23 后完整保留了仓颉二进制代码混淆管线，支持符号混淆、控制流平坦化、虚假控制流、常量/字符串混淆等保护手段：

| 选项 | 说明 |
|---|---|
| `--obf-level=<1..9>` | 控制混淆强度等级。 |
| `--obf-seed=<N>` | 指定伪随机数种子，确保相同源码与种子产出确定性的混淆结果。 |
| `--obf-config=<file>` | 通过配置文件精细控制需混淆或豁免的包、类、函数与混淆策略。 |
| `--obf-sym-prefix=<prefix>` | 为混淆后的符号添加统一前缀。 |
| `--obf-sym-input-mapping=<file>` | 导入已有符号映射表（用于增量/多库一致混淆）。 |
| `--obf-sym-output-mapping=<file>` | 导出本次编译生成的符号映射表（供 `cjtrace-recover` 还原线上堆栈）。 |
| `--obf-apply-mapping-file=<file>` | 应用已有符号映射文件。 |

完整混淆配置项与堆栈还原流程可同时参考 [`cjc` 编译选项](../Appendix/compile_options.md) 与 [异常堆栈信息还原工具](../../tools/cmd-tools/cjtrace_recover_manual.html)。

---

## Sanitizer 与覆盖率插桩

`cjcj` 支持 LLVM 23 原生 Sanitizer 与 SanitizerCoverage 插桩，用于定位 C FFI 越界、数据竞争以及配合 Fuzz 引擎采集代码覆盖率：

```bash
# AddressSanitizer（定位原生内存越界与非法访问）
cjc -g --sanitize=address --sanitize-set-rpath main.cj -o app_asan

# ThreadSanitizer（定位多线程数据竞争）
cjc -g --sanitize=thread --sanitize-set-rpath main.cj -o app_tsan

# Hardware-Assisted ASan（AArch64 / Android 等平台）
cjc -g --sanitize=hwaddress main.cj -o app_hwasan
```

> **提示**：启用 Sanitizer 时，运行时会自动将 `cjthread` 默认协程栈大小提升至 `2048KB`（`2MB`），以容纳插桩产生的额外栈帧开销。

覆盖率插桩选项包括：
- `--sanitizer-coverage-level=0|1|2`
- `--sanitizer-coverage-inline-8bit-counters`
- `--sanitizer-coverage-inline-bool-flag`
- `--sanitizer-coverage-trace-pc-guard`
- `--sanitizer-coverage-pc-table`
- `--sanitizer-coverage-stack-depth`
- `--sanitizer-coverage-trace-compares`
- `--sanitizer-coverage-trace-memcmp`

---

## 编译剖析、IR 校验与差分测试

### 1. Chrome Tracing 编译耗时剖析：`--time-trace`

在排查大型工程编译瓶颈时，可传入 `--time-trace` 生成 Chrome Tracing JSON 文件，使用 `chrome://tracing` 或 [Perfetto UI](https://ui.perfetto.dev/) 打开即可直观查看词法、语法、语义检查、CHIR 优化与 LLVM 代码生成各阶段的精确耗时：

```bash
cjc -O2 --time-trace=trace.json main.cj -o app
```

### 2. 内建 GC 不变量 IR 校验：`CJCJ_VERIFY_IR=1`

自 `v0.0.4` 起，`cjcj` 内置了专门针对仓颉托管指针、地址空间与安全点不变量的 LLVM IR 校验器 `cj-ir-verify`。在调试优化异常或向社区提交编译器 Bug 报告时，可通过环境变量开启：

```bash
CJCJ_VERIFY_IR=1 cjc -O2 main.cj -o app
```

若某个优化 Pass 破坏了 GC 指针不变量，编译器会在代码生成阶段立即 fail-closed 报错并输出违例 IR。

### 3. 优化与 GC 差分测试套件（`gc_opt_differential`）

自 `v0.0.5` 起，`cjcj` 主仓内置了 `tests/gc_opt_differential/` 差分验证框架：以 `-O0` 的退出码、标准输出与标准错误作为基准 Oracle，自动将同一程序在 `-O2`、`-O2 -g`、`-O3`、`ThinLTO (--dy-std)`、`ThinLTO (--static-std)` 下交叉编译，并在默认堆与 `cjHeapSize=8MB` 高频 GC 压力下双轮比对结果。

在 `cjcj` 源码仓根目录可按如下方式运行：

```bash
# 运行完整手写回归用例集
python3 tests/run.py gc_opt_differential --sdk /path/to/cangjie --out /tmp/diff_out

# 使用确定性种子生成 200 个随机模糊程序做差分验证
python3 tests/gc_opt_differential/run.py --sdk /path/to/cangjie --fuzz 200 --seed 1000

# 运行内置的 25 项故障注入自检，验证 Oracle 检测器自身无盲区
python3 tests/gc_opt_differential/run.py --sdk /path/to/cangjie --self-test
```
