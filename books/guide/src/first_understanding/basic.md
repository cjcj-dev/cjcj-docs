# 初识仓颉语言

仓颉编程语言（Cangjie）是一门面向全场景应用开发的通用编程语言，兼顾开发效率、类型与内存安全以及原生运行性能。**cjcj** 是使用仓颉语言从零自举实现的仓颉编译器、**LLVM 23.1.8** 代码生成后端与**分代并发 ZGC** 运行时工具链，向上提供与官方仓颉高度一致的语言语义与完整开发者工具集，在底层引入多项面向现代生产环境的架构升级。

> **配套手册导航**
>
> - **[API 参考手册](../../api/)**：完整 `std`（40 个包）与 `stdx`（31 个包）中文 API 参考，含 `v0.0.6` 原生 Local Mode API 与 Wasm32 覆盖说明。
> - **[工具指南](../../tools/)**：`cjpm`、`cjdb`（LLDB 23）、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`HLE`、`LSPServer` 等完整工具链使用手册。

---

## 仓颉语言核心特性

- **语法简明高效**：提供插值字符串、主构造函数、Flow 表达式、`match` 模式匹配与重导出等语法，减少样板代码、提升表达力。
- **多范式编程**：融合函数式（高阶函数、代数数据类型、模式匹配、泛型）、面向对象（封装、接口、继承、子类型多态）与命令式（值类型 `struct`、全局函数）编程范式。
- **静态强类型与类型安全**：在编译期通过严格的类型检查与类型推断尽早识别错误，降低运行时风险并便于大型工程维护。
- **内存安全与可控生命周期**：默认由自动垃圾回收器管理堆内存并在运行时提供数组越界与整数溢出检查；同时支持实验性 [局部内存管理（Local Mode）](../local_mode/local_mode.md)，可在热点路径中静态约束对象不逃逸。
- **轻量级高并发**：提供用户态抢占式轻量级线程（`cjthread` 协程）与简洁易用的并发同步原语，配合低停顿分代并发 GC 支撑高并发服务。
- **跨语言与跨平台生态**：支持 C / Java / Objective-C 互操作与原生多平台构建，覆盖桌面、服务器、移动端与 WebAssembly 场景。
- **元编程与领域扩展**：提供基于词法宏的编译期代码变换能力，以及尾随 Lambda、属性与操作符重载，便于构建声明式框架与 EDSL。
- **丰富的标准库与 `stdx` 扩展库**：涵盖数据结构、算法、数学计算、正则、文件系统、网络通信、HTTP / TLS、JSON、编解码、加解密与单元测试等能力。

---

## `cjcj` 工具链架构升级

在完整覆盖 `cjc`、`cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle` 与 `cjbind` 工具集的同时，`cjcj` 在底层实现了以下核心升级：

- **纯仓颉自举编译器**：由 20 个核心仓颉包构成（`lex` → `parse` → `sema` → `chir` → `codegen` → `driver`），采用 Pure-Arena 内存管理、基于 Revision 的增量查询引擎与进程内 LLVM 降级管线。
- **LLVM 23.1.8 最小侵入式后端**：自 `v0.0.4` 起全面迁移至 LLVM 23.1.8 与 Opaque Pointers，仓颉专用优化与安全点 Pass 解耦为独立的 `llvm_passes` 插件/归档架构，便于持续跟进上游 LLVM 新特性（详见 [LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md)）。
- **分代并发 ZGC 运行时**：在 `cangjie-runtime` 中实现年轻代与老年代并发标记、并发转移、线程握手与写/读屏障协同，结合紧凑栈图与 fail-closed 栈图守卫（`v0.0.5`），兼顾亚毫秒级 STW 停顿与高并发吞吐（详见 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)）。
- **全原生平台 Local Mode**：在所有非 Wasm 原生目标（Linux / macOS / Windows）上支持实验性模态类型（`@ local!`、`@ local?`、`@ ~local`、`Copyable`、`demode`、`exclave`），将不逃逸临时对象放入函数级 local region 以降低 GC 压力（详见 [局部内存管理（Local Mode）](../local_mode/local_mode.md)）。
- **WebAssembly (Wasm32) 端到端支持**：内置 `wasm32-wasi`（36 个 `std.*` + 23 个 `stdx.*` 包）与 `wasm32-js`（34 个 `std.*` + 20 个 `stdx.*` 包）双目标工具链、`wasm-ld`、WASI sysroot、非移动精确 Mark-Sweep GC（`CJ_WASM_GOGC` 调优、post-STW 终结器与 ZGC 对齐 `WeakRef`）以及 JSPI 上下文切换守卫（详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)）。
- **开箱即用的轻量分发**：默认采用 LLD 链接器并移除 `libboundscheck` 外部依赖，`cjdb` 基于 LLDB 23 并随 SDK 打包独立 Python 3.11 运行时。

---

## `v0.0.6` 全平台支持矩阵（5 宿主 / 15 目标）

当前最新正式发布版本为 **`v0.0.6`**，每次发布均提供 **5 个宿主 SDK**、**10 个交叉编译整合包**（合计 15 个平台包）以及 **6 个独立 `stdx` 扩展库**（5 个原生宿主平台 + 1 个平台无关 `cjcj-stdx-0.0.6-wasm.zip`，所有归档均附带同名 `.sha256` 校验文件）：

| 宿主平台 | 宿主目标 Triple | 发布归档 | 内置交叉目标 | 独立 `stdx` |
|---|---|---|---|---|
| **Linux x64** | `x86_64-unknown-linux-gnu` | `cjcj-0.0.6-linux-x64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.6-linux-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.6-linux-x64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.6-linux-x64-ohos.tar.gz` | `ohos-aarch64`、`ohos-x86_64`、`windows-x64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.6-linux-x64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-js` | `cjcj-stdx-0.0.6-wasm.zip` |
| **Linux aarch64** | `aarch64-unknown-linux-gnu` | `cjcj-0.0.6-linux-aarch64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.6-linux-aarch64.zip` |
| **macOS Apple Silicon** | `aarch64-apple-darwin` | `cjcj-0.0.6-darwin-arm64.tar.gz` | — | `cjcj-stdx-0.0.6-darwin-arm64.zip` |
| ↳ iOS 整合包 | — | `cjcj-0.0.6-darwin-arm64-ios.tar.gz` | `ios-aarch64`、`ios-simulator-aarch64`、`ios-simulator-x86_64` | — |
| ↳ Android 整合包 | — | `cjcj-0.0.6-darwin-arm64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.6-darwin-arm64-ohos.tar.gz` | `ohos-aarch64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.6-darwin-arm64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-js` | `cjcj-stdx-0.0.6-wasm.zip` |
| **macOS Intel** | `x86_64-apple-darwin` | `cjcj-0.0.6-darwin-x64.tar.gz` | — | `cjcj-stdx-0.0.6-darwin-x64.zip` |
| **Windows x64** | `x86_64-w64-mingw32` | `cjcj-0.0.6-windows-x64.zip` | — | `cjcj-stdx-0.0.6-windows-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.6-windows-x64-android.zip` | `android-aarch64`、`linux-x64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.6-windows-x64-ohos.zip` | `ohos-aarch64`、`ohos-x86_64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.6-windows-x64-wasm.zip` | `wasm32-wasi`、`wasm32-js` | `cjcj-stdx-0.0.6-wasm.zip` |

---

## 与官方仓颉 SDK 的关键差异

| 维度 | `cjcj`（v0.0.6） | 官方仓颉 SDK |
|---|---|---|
| **编译器实现** | 仓颉语言全自举（20 个仓颉包，Pure-Arena 内存管理） | C++ 实现 |
| **LLVM 后端版本** | **LLVM 23.1.8**（Opaque Pointers + 独立 `llvm_passes` 插件） | LLVM 15 |
| **垃圾回收器** | **分代并发 ZGC**（年轻代/老年代并发标记与转移、亚毫秒 STW、fail-closed 栈图守卫） | 并发复制/整理 GC |
| **Local Mode** | 全非 Wasm 原生平台（Linux / macOS / Windows）均支持降级与栈/区域分配 | 仅特定实验分支/受限平台 |
| **WebAssembly** | 内置 `wasm32-wasi`（36 `std.*` + 23 `stdx.*`）与 `wasm32-js`（34 `std.*` + 20 `stdx.*`），含 `wasm-ld`、WASI sysroot、Wasm GC、终结器/WeakRef 与 JSPI 运行时 | 无内置 Wasm32 后端 |
| **优化与代码生成** | CHIR + LLVM 双层 PEA、尾递归消除、ThinLTO WPD 去虚化、Caller-Locality 排序、`-Os`/`-Oz`、`--target-cpu` | 标准优化管线 |
| **调试器 (`cjdb`)** | 基于 **LLDB 23**，随包内置独立 Python 3.11（开箱即用，不依赖系统 Python 3.11） | 基于旧版 LLDB，依赖系统 Python 3.11 |
| **链接与外部依赖** | 默认 LLD + `--gc-sections`，全面移除 `libboundscheck` 外部运行时依赖 | 依赖外部 `libboundscheck` |
| **编译剖析与自检** | 支持 Chrome Tracing `--time-trace`、`CJCJ_VERIFY_IR=1` 校验与 `gc_opt_differential` 差分测试 | 无内置 `cj-ir-verify` |

---

## 组件仓库一览

`cjcj` 完整工具链由以下开源仓库协同构建（精确版本锁定见主仓 `build/pins.json`）：

- **[cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)** — 仓颉自举编译器本体、独立 `llvm_passes` 与跨平台构建/发布编排
- **[cjcj-dev/cjcj-llvm](https://github.com/cjcj-dev/cjcj-llvm)** — LLVM 23.1.8 后端与仓颉安全点/栈图补丁
- **[cjcj-dev/cangjie-runtime](https://github.com/cjcj-dev/cangjie-runtime)** — 分代并发 ZGC 运行时、Wasm32 运行时与标准库
- **[cjcj-dev/cangjie-stdx](https://github.com/cjcj-dev/cangjie-stdx)** — `stdx` 官方扩展库（HTTP / TLS / JSON / Crypto / Fuzz 等）
- **[cjcj-dev/cjcj-tools](https://github.com/cjcj-dev/cjcj-tools)** — `cjpm`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle`
- **[cjcj-dev/cjcj-docs](https://github.com/cjcj-dev/cjcj-docs)** — 本文档站点源码

---

## 阅读路线建议

- **快速上手**：推荐使用 [`cjv`](https://github.com/Zxilly/cjv) 一键安装 `cjcj`（参见 [安装与环境配置](./install.md)），并跟随 [运行第一个仓颉程序](./hello_world.md) 跑通编译与运行。
- **语言核心与运行时**：依次学习基本概念、数据类型、函数、结构体、枚举、类与接口、泛型、扩展、集合与异常处理，并按需深入了解 [局部内存管理（Local Mode）](../local_mode/local_mode.md) 与 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)。
- **构建优化与跨平台**：查阅 [LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md)、[交叉编译](../compile_and_build/cross_compilation.md)、[WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)，以及配套的 [API 参考手册](../../api/) 与 [工具指南](../../tools/)。
- **版本演进**：历次发布更新与组件锚点见 [版本变更日志 (v0.0.1–v0.0.6)](../Appendix/changelog.md)。
