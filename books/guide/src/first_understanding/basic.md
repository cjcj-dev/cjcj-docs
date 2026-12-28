# 初识仓颉语言

仓颉编程语言（Cangjie）是一门面向通用与系统级应用开发的编程语言，兼顾开发效率、类型与内存安全以及原生运行性能。**cjcj** 是仓颉编程语言的自举实现，包含纯仓颉编写的编译器前端、**LLVM 23.1.8** 代码生成后端、**分代并发 ZGC** 与纯仓颉自举运行时组件（**`cjcj-runtime`**），并提供完整的仓颉开发者工具集。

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
- **LLVM 23.1.8 最小侵入式后端与系统级代码生成**：自 `v0.0.4` 起迁移至 LLVM 23.1.8 与 Opaque Pointers，仓颉专用优化与安全点 Pass 解耦为独立的 `llvm_passes` 插件/归档架构；`v0.0.8` 支持内联汇编语法 `asm(...)` 与 `globalAsm(...)`（带 ZGC 寄存器类型安全检查）、`--freestanding` 裸机无运行时编译模式、`@RuntimeFn` 函数体静态证明 `gc-leaf` 降级、裸 `CPointer` C11 原子与内存栅栏内建，以及 `--target-cpu` / `--target-features` 微架构特性控制（详见 [LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md) 与 [仓颉-C 互操作](../FFI/cangjie-c.md)）。
- **分代并发 ZGC 与纯仓颉自举运行时（`cjcj-runtime`）**：在 `cangjie-runtime` 中实现年轻代与老年代并发标记、并发转移、单趟线程握手同步与读写屏障协同，结合紧凑栈图与 fail-closed 栈图守卫，将 STW 停顿控制在亚毫秒级；`v0.0.8` 引入纯仓颉自举运行时 `cjcj-runtime`，在 Wasm32 单线程目标默认启用纯仓颉 `rt_wasm` 堆（`CJW_SELFHOST_HEAP=ON`），并在 Linux `x86_64` 原生运行时（`CJCJ_SELFHOST_RUNTIME=ON`）中直接通过 `cjc --freestanding -O2` 合入 `rt_asm..rt_eh` 7 个纯仓颉包与 88 个直接仓颉 ABI 导出符号，配合 `--runtime-abi=cangjie` 消除高频运行时谓词与休眠调用的 C 桩过渡开销（详见 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)）。
- **全原生平台 Local Mode**：在所有非 Wasm 原生目标（Linux / macOS / Windows）上支持实验性模态类型（`@ local!`、`@ local?`、`@ ~local`、`Copyable`、`demode`、`exclave`），将不逃逸临时对象放入函数级 local region 以降低 GC 压力（详见 [局部内存管理（Local Mode）](../local_mode/local_mode.md)）。
- **WebAssembly (Wasm32) 四大目标与浏览器端编译器 SDK**：覆盖 `wasm32-wasi`（36 个 `std.*` + 23 个 `stdx.*` 包）、`wasm32-wasip2`（WASI 0.2 组件模型，37 个 `std.*` + 25 个 `stdx.*` 包）、`wasm32-wasip3`（`v0.0.8` 新增 WASI 0.3 异步组件模型，内置 `waitable-set` 异步挂起运行时及基于 `wasi:sockets@0.3.0` / `wasi:http@0.3.0` 的 `std.net` 与 `stdx.net.http`）以及 `wasm32-js`（35 个 `std.*` + 20 个 `stdx.*` 包，含 `@JS` / `@JSExport` 宿主互操作、全自动多栈并发 JSPI `--experimental --wasm-stack-switching` 与无文件系统 `std.unittest`）；同时提供纯 ESM **浏览器端双模式编译器 SDK**（`cjcj-v0.0.8-wasm32-js-browser-sdk.tar.gz`，支持 `fast` 单模块快编与 `llvm` 完整 `std.*` + LLVM 23 `-O2/-Oz` + `wasm-ld` 浏览器内直接编译运行，详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)）。
- **开箱即用的轻量分发与实测一致性**：默认采用 LLD 链接器并移除 `libboundscheck` 外部依赖，`cjdb` 基于 LLDB 23 并随 SDK 打包独立 Python 3.11 运行时。`v0.0.8` 通过 40,955 例核心 HLT 一致性测试（通过 39,087 例，`95.44%`，其中 `compiler/cjnative` 28,023/28,416 = `98.62%`，相对 `v0.0.7` 零回归，纯仓颉 ABI 运行时额外修复 17 例既有失败），并在 `N=7` 交错基准测试中相对 `v0.0.7` 取得 38 项原生负载几何平均 **`1.126×`**（`cjcj-runtime` 下 **`1.129×`**）、`stdx` **`1.466×–1.508×`**、自举前端编译速度 **`1.270×`（`-O0`）/ `1.228×`（`-O2`）** 以及 Wasm32 二进制体积 **`-16.7%`** 的实测提升。

---

## `v0.0.8` 全平台支持矩阵（5 宿主 / 15 目标 + 浏览器编译器 SDK）

当前最新正式发布版本为 **`v0.0.8`**，每次发布均提供 **5 个宿主 SDK**、**10 个交叉编译整合包**（合计 15 个平台包）、**6 个独立 `stdx` 扩展库**（5 个原生宿主平台 + 1 个平台无关 `cjcj-stdx-0.0.8-wasm.zip`）以及独立的**浏览器端 Wasm 编译器 SDK**（`cjcj-v0.0.8-wasm32-js-browser-sdk.tar.gz`），所有归档均附带同名 `.sha256` 校验文件：

| 宿主平台 | 宿主目标 Triple | 发布归档 | 内置交叉目标 | 独立 `stdx` |
|---|---|---|---|---|
| **Linux x64** | `x86_64-unknown-linux-gnu` | `cjcj-0.0.8-linux-x64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.8-linux-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.8-linux-x64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.8-linux-x64-ohos.tar.gz` | `ohos-aarch64`、`ohos-x86_64`、`windows-x64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.8-linux-x64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） | `cjcj-stdx-0.0.8-wasm.zip` |
| **Linux aarch64** | `aarch64-unknown-linux-gnu` | `cjcj-0.0.8-linux-aarch64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.8-linux-aarch64.zip` |
| **macOS Apple Silicon** | `aarch64-apple-darwin` | `cjcj-0.0.8-darwin-arm64.tar.gz` | — | `cjcj-stdx-0.0.8-darwin-arm64.zip` |
| ↳ iOS 整合包 | — | `cjcj-0.0.8-darwin-arm64-ios.tar.gz` | `ios-aarch64`、`ios-simulator-aarch64`、`ios-simulator-x86_64` | — |
| ↳ Android 整合包 | — | `cjcj-0.0.8-darwin-arm64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.8-darwin-arm64-ohos.tar.gz` | `ohos-aarch64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.8-darwin-arm64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） | `cjcj-stdx-0.0.8-wasm.zip` |
| **macOS Intel** | `x86_64-apple-darwin` | `cjcj-0.0.8-darwin-x64.tar.gz` | — | `cjcj-stdx-0.0.8-darwin-x64.zip` |
| **Windows x64** | `x86_64-w64-mingw32` | `cjcj-0.0.8-windows-x64.zip` | — | `cjcj-stdx-0.0.8-windows-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.8-windows-x64-android.zip` | `android-aarch64`、`linux-x64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.8-windows-x64-ohos.zip` | `ohos-aarch64`、`ohos-x86_64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.8-windows-x64-wasm.zip` | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） | `cjcj-stdx-0.0.8-wasm.zip` |
| **Browser (ESM / Wasm)** | `wasm32-unknown-js` | `cjcj-v0.0.8-wasm32-js-browser-sdk.tar.gz` | 浏览器内直接编译并运行 `wasm32-js`（`fast` + `llvm` 双模式） | — |

---

## 与 C++ 参考实现（原版 cjc）的差异

| 维度 | `cjcj`（v0.0.8） | C++ 参考实现（cjc） |
|---|---|---|
| **编译器实现** | 仓颉语言全自举（20 个仓颉包，Pure-Arena 内存管理与 Local Mode 并行 Sema） | C++ 实现 |
| **LLVM 后端版本** | **LLVM 23.1.8**（Opaque Pointers + 独立 `llvm_passes` 插件 + ELF `SHF_LINK_ORDER` 元数据回收） | LLVM 15 |
| **垃圾回收与自举运行时** | **分代并发 ZGC** + **`cjcj-runtime` 纯仓颉自举模块**（Wasm32 默认纯仓颉 `rt_wasm` 堆；Linux `x86_64` 合入 7 个 `--freestanding` 纯仓颉包并支持 `--runtime-abi=cangjie`） | C/C++ 并发复制/整理 GC |
| **底层与裸机能力** | 支持内联汇编表达式 `asm(...)` 与顶层汇编声明 `globalAsm(...)`（带 ZGC 类型守卫）、`--freestanding` 无运行时编译、`@RuntimeFn` `gc-leaf` 证明与裸 `CPointer` C11 原子内建 | 仅通过外部 C / 汇编文件互操作 |
| **Local Mode** | 全非 Wasm 原生平台（Linux / macOS / Windows）均支持并行类型检查、降级与栈/区域分配 | 仅特定实验分支/受限平台 |
| **WebAssembly** | 支持 `wasm32-wasi`、`wasm32-wasip2`（WASI 0.2）、`wasm32-wasip3`（WASI 0.3 异步组件 + `wasi:sockets`/`wasi:http` 0.3）与 `wasm32-js`，并提供浏览器内双模式编译器 SDK（`cjc-browser-sdk.mjs`） | 无内置 Wasm32 后端 |
| **优化与代码生成** | CHIR + LLVM 双层 PEA、类/`Option`/嵌套结构体 SROA、被支配 ZGC 屏障消除、基于 `CJFuncTable` 值的 WPD、位操作内建降级、`-Os`/`-Oz`、`--target-cpu`、`--target-features` | 标准优化管线 |
| **调试器 (`cjdb`)** | 基于 **LLDB 23**，随包内置独立 Python 3.11（开箱即用，不依赖系统 Python 3.11） | 基于旧版 LLDB，依赖系统 Python 3.11 |
| **链接与外部依赖** | 默认 LLD + `--gc-sections`，全面移除 `libboundscheck` 外部运行时依赖 | 依赖外部 `libboundscheck` |
| **编译剖析与自检** | 支持 Chrome Tracing `--time-trace`、`CJCJ_VERIFY_IR=1` 校验与 `gc_opt_differential` 差分测试 | 无内置 `cj-ir-verify` |

---

## 组件仓库一览

`cjcj` 完整工具链由以下开源仓库协同构建（精确版本锁定见主仓 `build/pins.json`）：

- **[cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)** — 仓颉自举编译器本体、独立 `llvm_passes`、浏览器编译器 SDK 与跨平台构建/发布编排
- **[cjcj-dev/cjcj-llvm](https://github.com/cjcj-dev/cjcj-llvm)** — LLVM 23.1.8 后端与仓颉安全点/栈图/屏障消除补丁
- **[cjcj-dev/cangjie-runtime](https://github.com/cjcj-dev/cangjie-runtime)** — 分代并发 ZGC 运行时、Wasm32 运行时与标准库
- **[cjcj-dev/cjcj-runtime](https://github.com/cjcj-dev/cjcj-runtime)** — 纯仓颉编写的自举运行时包集合（`rt_asm`、`rt_sys`、`rt_mem`、`rt_obj`、`rt_loader`、`rt_sync`、`rt_eh`、`rt_zgc`、`rt_sched`、`rt_wasm`、`rt_api`）
- **[cjcj-dev/cangjie-stdx](https://github.com/cjcj-dev/cangjie-stdx)** — `stdx` 扩展库（HTTP / TLS / JSON / Crypto / Fuzz 等）
- **[cjcj-dev/cjcj-tools](https://github.com/cjcj-dev/cjcj-tools)** — `cjpm`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle`
- **[cjcj-dev/cjcj-docs](https://github.com/cjcj-dev/cjcj-docs)** — 本文档站点源码

---

## 下一步

- 安装与上手：通过 [`cjv`](https://github.com/Zxilly/cjv) 或归档安装工具链（见 [安装与环境配置](./install.md)），然后完成 [运行第一个仓颉程序](./hello_world.md)。
- 运行时与构建专题：按需查阅 [局部内存管理（Local Mode）](../local_mode/local_mode.md)、[分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)、[LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md)、[仓颉-C 互操作（含 `asm(...)` 与 `--freestanding`）](../FFI/cangjie-c.md)、[交叉编译](../compile_and_build/cross_compilation.md) 与 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)。
- 版本历史：见 [版本变更日志 (v0.0.1–v0.0.8)](../Appendix/changelog.md)。
