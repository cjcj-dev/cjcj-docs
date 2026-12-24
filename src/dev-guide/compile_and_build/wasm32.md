# WebAssembly (Wasm32) 开发指南

`cjcj` 内置端到端的 **WebAssembly (`wasm32`)** 编译后端与专用运行时，无需依赖外部 Emscripten 工具链即可直接将仓颉代码编译为独立 `.wasm` 模块，并在 WASI 宿主（Node.js / Wasmtime 等）或浏览器 JS 环境中运行。

---

## 获取 Wasm32 工具链

在 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 下载对应宿主平台的 `-wasm` 整合包（包含完整宿主 SDK、`wasm32-wasi` 预编译标准库与运行时、`wasm-ld`、`wasi-sysroot` 21.0 以及内置运行脚本 `tools/wasm/run_wasi.mjs`）：

- Linux x64：`cjcj-0.0.5-linux-x64-wasm.tar.gz`
- macOS Apple Silicon：`cjcj-0.0.5-darwin-arm64-wasm.tar.gz`
- Windows x64：`cjcj-0.0.5-windows-x64-wasm.zip`

解压并激活 `envsetup` 即可开始编译（安装方法见 [安装与环境配置](../first_understanding/install.md)，其他目标的交叉编译包见 [交叉编译](./cross_compilation.md)）。

---

## 编译与运行第一个 Wasm32 程序

### 1. 编译为 WASI 模块

```cangjie
// hello.cj
main() {
    println("Hello, wasm32-wasi!")
}
```

使用 `--target=wasm32-wasi` 编译：

```bash
cjc --target=wasm32-wasi -O2 hello.cj -o hello.wasm
```

> **提示**：对于体积敏感的 Web / 边缘部署，可以改用 `-Oz` 优化级别以显著减小 `.wasm` 产物体积（参见 [LLVM 23 后端与编译优化](./llvm23_opt.md)）。

### 2. 运行 `.wasm` 模块

方式一：使用 SDK 内置的 Node.js WASI 运行器（要求 Node.js `>= 20`）：

```bash
node "$CANGJIE_HOME/tools/wasm/run_wasi.mjs" hello.wasm
```

方式二：使用独立 WASI 运行时（如 [Wasmtime](https://wasmtime.dev/)）：

```bash
wasmtime hello.wasm
```

若程序需要读取环境变量或访问宿主目录，可按宿主运行时规则透传参数（例如 Wasmtime 使用 `--env KEY=VAL --dir=.`）。

---

## Wasm32 编译选项与执行模型

### 目标 Triple 与特性选项

| 选项 | 说明 |
|---|---|
| `--target=wasm32-wasi` | 标准 WASI Preview 1 目标，默认产出独立 WASI Command 可执行模块（含 `std.fs` 支持）。 |
| `--target=wasm32-js` | 面向浏览器/JS 宿主的实验性目标，配合 `--wasm-js-asset` 打包 JS 胶水与静态资源。 |
| `--wasm-threads` | 启用 WebAssembly Threads（原子指令与共享线性内存），链接 `wasm32-wasi-threads` 运行时。 |
| `--wasm-tail-call` | 启用 WebAssembly Tail Call 扩展指令。 |
| `--wasm-relaxed-simd` | 启用 WebAssembly Relaxed SIMD 扩展指令。 |
| `--wasm-js-asset <file>` | 仅适用于 `wasm32-js` 目标，声明需随输出一同携带的 JS/静态资源文件（可重复指定）。 |

### 运行时执行模式：WASI、Reactor 与 JSPI

`cangjie-runtime` 的 Wasm32 运行时（`runtime/src/wasm/`）内置了对以下宿主集成模式的支持：

1. **WASI Command 模式**：常规 `_start` 入口，启动期完成静态根注册并启用 GC，执行 `main()` 后退出。
2. **Reactor 库模式（`CjWasmReactor`）**：适用于被宿主多次按需调用导出函数的无 `_start` 长生命周期模块。
3. **WASI / JS Threads 模式（`CjWasmThreads`）**：启用 `--wasm-threads` 后通过 `_Thread_local` 维护每线程阴影根栈与堆锁同步，支持 `wasi-threads` 与 `js-threads` 测试套件。
4. **JSPI 异步挂起集成（`CjWasmJspi`）**：通过 `cjw_jspi_call` 桥接 WebAssembly JavaScript Promise Integration（JSPI），在调用可能挂起引擎栈的异步宿主 import 前后安全保存并恢复当前线程的阴影根栈（`__cj_root_top`）与飞行中异常状态，避免异步挂起期间发生 GC 漏根。
   - **当前约束**：JSPI 仅切换 Wasm 引擎栈而不自动切分线性内存 `__stack_pointer`，因此同一线程目前仅允许**单层非重叠** JSPI 挂起；若在前一次挂起尚未恢复前发起第二次重叠挂起，运行时会主动 trap 以防止栈帧覆盖。

---

## Wasm32 垃圾回收与 `CJ_WASM_GOGC` 调优

不同于原生平台的 [分代并发 ZGC](../concurrency/zgc_runtime.md)，Wasm32 平台采用专为线性内存设计的**非移动精确标记-清除（Non-Moving Mark-Sweep）回收器**，在 `v0.0.5` 中完成了深度分配与回收性能优化：

- **线性内存堆布局**：按 Wasm 页从线性内存通过 `memory.grow` 按需扩展，内部划分为 4 KiB 块、分档小对象 size class、大对象连续块区间以及按 8 字节粒度维护的旁路分配/标记位图。
- **v0.0.5 分配与回收优化**：新增**块内位图游标**、**4 级空闲区间索引**、**TLAB 批量分配**与**双位图交换（Double-Bitmap Swap）**，大幅降低高频分配与清扫开销。
- **根发现机制**：编译器最后一个 IR Pass 自动插入**阴影根栈（Shadow Root Frame, `CjwRootFrame`）**，结合静态根表与运行时内部根槽位完成根集合枚举；堆内对象则依据 `TypeInfo`/`GCTib` 元数据进行精确遍历。

### Wasm32 GC 环境变量

在 WASI 宿主中传递以下环境变量即可实时调优或诊断 Wasm32 GC 行为：

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `CJ_WASM_GOGC` | `100` | GC 触发节奏百分比（类 Go `GOGC`）：在上一次 GC 存活字节数基础上新分配达到 `CJ_WASM_GOGC%` 时触发下次 GC（下限阈值 `8 MiB`）。设为 `off` 可关闭按比例自动触发（耗尽空闲块时仍会触发回收）。调大（如 `200`）可减少 GC 次数换取吞吐，调小（如 `50`）可压低线性内存峰值。 |
| `CJ_WASM_GC_STATS` | 关闭 | 设为 `1` 时在进程退出或回收阶段打印 Wasm 堆与 GC 统计信息（堆字节数、存活字节数、累计分配/释放量、回收次数等）。 |
| `CJ_WASM_GC_VERIFY` | 关闭 | 设为 `1` 在退出时执行全堆元数据一致性校验并输出一行摘要至 `stderr`；设为 `2` 额外列出所有无法追踪的 `TypeInfo` 名称。校验失败以退出码 `139` 终止。 |
| `CJ_WASM_GC_EVERY` | 关闭 | 设为 `1` 时在**每次**托管分配都强制执行一次完整 GC（用于测试阴影根栈覆盖度）。 |
| `CJ_WASM_GC_POISON` | 关闭 | 设为 `1` 时对已回收对象槽位写入特定哨兵字节模式，辅助定位生命周期问题。 |
| `CJ_WASM_HEAP_REDZONE` | 关闭 | 设为 `1` 时为每次分配附加 16 字节红区保护并启用回收槽位填充。 |
| `CJ_WASM_TRAP_ON_UNSUPPORTED` | 关闭 | 设为 `1` 时在触及未支持特性处立即触发 Wasm `unreachable` trap，而非以错误码 `135` 退出。 |

示例（以 Wasmtime 调优并查看 GC 统计）：

```bash
wasmtime --env CJ_WASM_GOGC=200 --env CJ_WASM_GC_STATS=1 hello.wasm
```

---

## 当前标准库支持矩阵（v0.0.5）

以下支持清单与 `cangjie-runtime` 源码中的 `WasmStdPackages.cmake` 保持一致：

| 分类 | 标准库包 | 状态 | 说明 |
|---|---|---|---|
| **核心与语言基础** | `std`、`std.core`、`std.overflow`、`std.convert`、`std.unicode` | ✅ 已支持 | 完整支持语言核心类型、异常（Wasm EH）与字符串处理 |
| **数据结构与算法** | `std.collection`、`std.sort`、`std.binary`、`std.math`、`std.math.numeric`、`std.random` | ✅ 已支持 | 全部纯计算与集合能力可用 |
| **I/O、环境与时间** | `std.console`、`std.io`、`std.env`、`std.argopt`、`std.time` | ✅ 已支持 | 基于 WASI Preview 1 系统调用实现 |
| **文件系统** | `std.fs` | ✅ `wasm32-wasi` 支持 | 依赖宿主预打开目录（preopened dirs）；`wasm32-js` 默认不编入 |
| **安全与同步** | `std.crypto`、`std.crypto.cipher`、`std.crypto.digest`、`std.sync`、`std.interop` | ✅ 已支持 | 基础摘要/加解密与同步原语可用 |
| **测试框架** | `std.unittest.{common,diff,mock,prop_test}` | ✅ 已支持 | 宏展开在宿主端执行，测试目标代码运行于 Wasm32 |
| **网络与进程** | `std.net`、`std.process`、`std.posix`、`std.database` | ❌ 暂不支持 | 受限 WASI Preview 1 缺乏完整套接字与进程派生能力 |
| **正则、反射与高级并发** | `std.regex`、`std.reflect`、`std.ref`、`std.objectpool`、`std.concurrent`、`std.collection.concurrent` | ❌ 暂不支持 | 依赖原生 PCRE2、动态元数据反射、弱引用/终结器或 `cjthread` 协程栈切换 |
| **扩展库 `stdx`** | `stdx.*` | ❌ 暂不支持 | 暂未提供 Wasm32 构建产物 |

> **当前 Wasm32 运行时已知边界**
>
> - 不支持 [Local Mode](../local_mode/local_mode.md)（`--enable-local-mode` 在 Wasm32 目标上会被编译器显式拒绝）。
> - Wasm32 GC 为非移动、非分代、单周期同步 Mark-Sweep；线性内存按 WebAssembly 规范只增不减（回收空间留在堆内部空闲表复用，不归还宿主）。
> - `WeakRef` 当前按强引用追踪，对象 finalizer 不会执行；不支持动态加载（`LoadCJLibrary`）。

---

## WASI 0.3 与后续演进路线

围绕 WebAssembly 生态，后续演进重点包括：

1. **WASI 0.3 与异步 I/O**：跟随 WASI 0.3 规范落地原生 `stream`/`future` 异步接口，打通 Wasm32 下的网络客户端/服务端（`std.net`）与非阻塞 I/O，替代当前仅限 WASI Preview 1 的同步调用面。
2. **多段线性栈与并发 JSPI**：为导出函数引入按调用隔离的线性栈段管理，解除当前单层非重叠 JSPI 挂起限制，并为更完善的浏览器异步互操作铺平道路。
3. **标准库覆盖面扩展**：逐步评估并补齐 `std.regex`（Wasm 静态交叉编译 PCRE2）、精简反射元数据与 `stdx` 纯计算子集（如 JSON / Encoding）。
4. **体积与性能持续优化**：结合 LLVM 23 `wasm-opt` / `-Oz`、Wasm Tail Call 与 Relaxed SIMD 特性进一步压缩 `.wasm` 分发体积与提升计算密集场景吞吐。
