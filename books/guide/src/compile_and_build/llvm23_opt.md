# LLVM 23 后端与编译优化

自 `v0.0.4` 起，`cjcj` 将底层代码生成基础设施从 LLVM 15 全面升级至 **LLVM 23.1.8**（Opaque Pointers），并建立了面向长期维护的最小侵入式 **`llvm_passes`** 插件架构。配合自举前端与 Pure-Arena CHIR 中端，`cjcj` 提供了涵盖性能、体积、链接期优化、代码混淆、内存检测与差分验证的完整工具链能力。

---

## LLVM 23.1.8 最小侵入式架构

- **独立 `llvm_passes` 插件/归档**：仓颉专用的安全点放置（Safepoint Placement）、GC 状态点重写（`CJRewriteStatepoint`）、被支配 ZGC 屏障消除（精确至安全点区间，覆盖对象字段与数组元素）、运行时内建降级（`CJRuntimeLowering`）、不可变类字段传播（`CJFinalFieldCSE`）与小端加载合并（`CJEndianLoadOpt`）等 Pass 全部独立封装在 `cjcj` 仓库的 `llvm_passes/` 中，对上游 LLVM 的 `PassBuilder.cpp` / `PassBuilderPipelines.cpp` / `PassRegistry.def` 保持零行侵入修改，并仅通过 `PassBuilder.h` 头文件访问器向 LTO 插件暴露 `ThinLTOImportSummary` / `LTOExportSummary` 摘要索引。
- **适配 LLVM 23 IR 与 GC 副作用建模**：支持 Opaque Pointers、`memory(...)` 枚举副作用属性与新版 `DbgRecord` 调试信息格式，同时保留完整 Obfuscator、Sanitizer 与 Debug Info 支持。仓颉 GC 读写与数组拷贝内建标记为 `willreturn` 以消除未使用的死引用读取（同时保护安全点根槽、`volatile cj.memset` 及循环内的弱引用读取不被 LICM 误外提），内联汇编（[`asm(...)`](../FFI/cangjie-c.md#内联汇编asm-与-globalasm)）调用自动跳过 `gc.statepoint` 包装，冷函数自动切换为紧凑型运行时屏障调用，AArch64 与 X86-64 的安全点轮询、栈边界检查及对象/数组 TLAB 分配快路径均进一步收紧。
- **紧凑栈图与 ELF `SHF_LINK_ORDER` 元数据回收**：采用入口相对函数映射表（Entry-Relative Function Map）与跨函数共享叶栈图，托管函数强制保留帧指针并通过 MIR 帧对称性校验。自 `v0.0.7` 起，ELF 目标上的紧凑 V3 `cjmeta_funcmap3` 段改用关联宿主函数符号的 `SHF_LINK_ORDER` 替代无条件 `SHF_GNU_RETAIN`（并在 LLD 的 `--icf` 与 `-r` 可重定位部分链接中专门保护函数映射表依赖），使 `--gc-sections` 在裁剪未引用托管函数时可一并回收其对应的 `cjmeta_funcmap3`、`cjmeta_methodinfo` 与 `cjmeta_stackmap` 元数据段。

---

## 优化级别与 CHIR / LLVM 协同优化

| 选项 | 适用场景 | 行为说明 |
|---|---|---|
| `-O0` | 日常开发与 `cjdb` 调试 | 关闭大部分优化以获得最快编译速度与最精准的调试体验（也是差分测试的基准配置）；非增量原生构建默认采用自适应模块切分（最高 16 分片）以避免小包过度切分并加速大包并行生成。 |
| `-O1` | 轻量优化 | 启用基础 CHIR 与 LLVM 标量优化，以及非逃逸直接调用闭包的捕获参数提升（省去闭包环境类堆分配），兼顾编译时间与运行速度。 |
| `-O2` | **推荐生产默认** | 启用完整 CHIR + LLVM 双层部分逃逸分析（PEA）与栈分配、普通类/具体泛型类/`Option<T>`/嵌套结构体及不逃逸对象聚合槽位的 CHIR SROA 标量化、不可变 `class` `let` 标量字段 `!cj.final` 跨调用 CSE 与循环外提、非 `open` 方法与内联后派发的全局/局部去虚化、被支配类型测试收窄与循环不变量 `TypeInfo` 外提、`Option<Ref>` Niche 压缩、CHIR 尾递归消除、`std.math` 位操作内建（`popcount` / `clz` / `ctz` / `bswap` / 旋转移位）直接降级、字面量移位零守卫与变量移位单次比较守卫、`std.binary` 大小端读取快路径内联与连续小端加载树合并（`CJEndianLoadOpt` + `llvm.bswap`）、`64×64→128` 单乘法宽乘降级、被支配 ZGC 屏障消除、循环向量化、Caller-Locality 函数排序以及单调工作量自适应并行模块切分（最高 24 分片）。 |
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

`cjcj` 支持基于 LLVM bitcode 的全程序链接期优化，自 `v0.0.3` 起引入面向封闭类层次的 **ThinLTO Whole-Program Devirtualization（WPD）** 可见性元数据，在 `v0.0.7` 中向 LTO post-link 管线无全局状态地传递每分区 `ThinLTOImportSummary` / `LTOExportSummary` 模块摘要索引，并在 `v0.0.8` 进一步支持面向仓颉 `CJFuncTable` 函数表与 `cj.vfe.info` 元数据的基于值的全程序去虚化（Value-Based WPD）。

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

## 目标微架构与指令集特性：`--target-cpu` 与 `--target-features`

通过 `--target-cpu=<cpu>`（需搭配 `--experimental`）与稳定选项 `--target-features <+feat,-feat,...>`，可指示进程内与外部 `opt` / `llc`、LTO / ThinLTO `lld` 以及增量编译缓存摘要统一采用指定的处理器微架构模型与细粒度指令集开关：

```bash
# 针对当前构建机本机 CPU 启用可用指令集（需配合 --experimental，仅限同构机器部署）
cjc --experimental -O2 --target-cpu=native main.cj -o app_native

# 针对指定服务器微架构生成兼容二进制
cjc --experimental -O2 --target-cpu=x86-64-v3 main.cj -o app_v3

# 使用 --target-features 按需开关特定硬件指令集扩展（无需 --experimental，可重复传入并自动按逗号合并至目标默认特性）
cjc -O2 --target-features=+avx2,+bmi2,-avx512f main.cj -o app_avx2

# ARM64 / Apple Silicon 示例
cjc --experimental -O2 --target-cpu=apple-m1 --target-features=+aes,+sha2 main.cj -o app_m1
```

对于自举运行时底层调用或裸机系统模块，还可进一步结合 [`--runtime-abi=cangjie`](../Appendix/compile_options.md#--runtime-abilegacy-ccangjie) 与 [`--freestanding`](../Appendix/compile_options.md#--freestanding) 控制运行时调用约定与零运行时依赖构建。

---

## `v0.0.10` 编译与代码生成优化

**静态 PGO** 用于构建自举编译器。第三阶段构建默认读取预先采集的执行计数，使用发布版 `cjc` 时无需为项目采集数据。在 Linux x86-64 上，以 `-O0 --jobs 4` 依次编译 `basic`、`utils` 和 `lex`，低负载下 6 轮交错对照的耗时中位数从 10.173 s 降至 9.621 s，节省 **5.43%**。

以下两项为 x86-64 上 `-O2` 生成代码的实测结果，每组交错运行 10 次，取耗时中位数。

| 优化 | 生效条件与行为 | 基准耗时 |
|---|---|---|
| 有界下标循环版本化 | 编译器能证明下标上界时，在循环入口检查数组长度。长度足够时执行省去重复边界检查的版本，否则执行原循环。 | 按 `(i & 4095) * 4` 从 16 KiB 数组读取大端整数，133.19 ms → 72.91 ms（`1.83×`） |
| 小整数幂特化 | 对指数为小整数常量（最大为 8）的幂运算使用平方求幂，保留原有溢出处理。 | 累加 `x ** 2 + x ** 3`，66.55 ms → 55.39 ms（`1.20×`） |

要查看 CHIR 的优化决策，可使用 [`--opt-remarks`](../Appendix/compile_options.md#--opt-remarkspath)。要分析编译各阶段的耗时，使用 `--time-trace`。

---

## `v0.0.8` 编译与运行性能实测（`N=7` 交错对照）

测试在 32 核 `x86_64` Linux 主机上用 `taskset` 绑定 8 核，预热 1 轮后交错执行 7 轮，校验 55 项负载的退出码和确定性输出摘要。两列加速比均以 `v0.0.7` 正式版为基准，低于 `1×` 表示慢于基准。它们不是两个运行时之间的直接比值。

这组测试与变更日志中 `std.core`、`std.unittest` 的 `N=3` 编译对照不同。使用 `cjcj-runtime` 时，标准库和 `stdx` 套件快于基准，但运行时套件（`0.923×`）和六个前端包的 `-O2` 冷构建（`0.888×`）慢于基准。

| 测试套件 | 负载数 | `v0.0.8`（C++ RT）相对 `v0.0.7` | `v0.0.8`（`cjcj-runtime` SO）相对 `v0.0.7` | 代表性实测项 |
|---|---:|---|---|---|
| **原生 ZGC 与运行时（Suite 1）** | 7 | **`1.007×`**（5/7 胜出） | **`0.923×`**（5/7 胜出） | `r1_alloc_throughput` **`1.215×`**（RSS 降低 `37%`：`398 MB` vs `630 MB`，`cjcj-runtime` 为 `363 MB`）；`r7_large_objects` **`1.247×`**（`cjcj-runtime`）；`r5_smr_stw` **`1.048×`**（最大 STW 降低 `1.12–1.90×`） |
| **标准库零 FFI 与集合（Suite 2）** | 12 | **`1.206×`**（9/12 胜出） | **`1.208×`**（6/12 胜出） | 栈上零 FFI 格式化与 UTF-8 快路径带来 `stringwriter` **`3.11–3.17×`**（RSS `-55%`）、`unicode_rune` **`2.72–3.55×`**（RSS `-62%`）、无系统调用 `objectpool` **`2.01–2.13×`** |
| **`stdx` 编解码与网络协议（Suite 3）** | 7 | **`1.466×`**（6/7 胜出） | **`1.508×`**（6/7 胜出） | `s3_hex_base64` **`2.36–2.39×`**（Hex 达 `2.98×`）、`s3_url_form` **`2.05–2.14×`**、`s3_http_chunked_small` **`1.52–1.77×`**、`s3_json_dom` **`1.32–1.39×`** |
| **CHIR / LLVM 代码生成（Suite 4）** | 12 | **`0.963×`**（6/12 胜出） | **`1.001×`**（5/12 胜出） | `cg_bit_popcount` **`1.13–1.25×`**、`cg_devirt_iface_single` **`1.06–1.09×`**、`cg_barrier_array_store` **`1.02–1.17×`** |
| **原生综合几何平均（Suites 1–4）** | **38** | **`1.126×`**（`+12.6%`） | **`1.129×`**（`+12.9%`） | 不包含编译器构建和 Wasm32 测试 |
| **编译器自身构建速度（Suite 5，6 个前端包 77,623 行）** | 2 | **`-O0` `1.270×`** · **`-O2` `1.228×`** | **`-O0` `1.170×`** · **`-O2` `0.888×`** | `cjpm -j 8` 冷构建中位耗时（`v0.0.7` → `v0.0.8` C++ 运行时）：`-O0` 为 `146.9 s` → `115.7 s`，`-O2` 为 `96.5 s` → `78.6 s` |
| **Wasm32（Suite 6，Wasmtime 51.0.2 & Node v23.11.1）** | 15 | **产物体积 `-16.7%`（`1.20×` 更小）** | **初始线性内存 `-29.6%`（`19` vs `27` 页）** | 默认开启 `CJW_SELFHOST_HEAP=ON` 纯仓颉 `rt_wasm` 堆相对 C 堆仅增加 **`+3.5 KiB`（`+0.35%`）** 二进制体积 |

在一致性方面，`v0.0.8` 完整运行 **40,955 例**核心 HLT 测试集，通过 **39,087 例（`95.44%`）**，其中 `compiler/cjnative` 通过 **28,023 / 28,416 例（`98.62%`）**，相对 `v0.0.7` **0 未修复回归**。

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
