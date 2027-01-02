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

## `cjcj` 工具链架构与核心能力

在完整覆盖 `cjc`、`cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle` 与 `cjbind` 工具集的基础上，`cjcj` 的编译器、运行时与多目标后端具备以下核心能力：

- **纯仓颉自举编译器与 `cjcj.plugin` 插件体系**：由 20 个核心仓颉包构成（`lex` → `parse` → `sema` → `chir` → `codegen` → `driver`），采用 Pure-Arena 内存管理、基于 Revision 的增量查询引擎与进程内 LLVM 降级管线；内置 `cjcj.plugin` 多阶段编译器插件 SDK（支持原生动态库与沙箱化 WASI Wasm，集成 `cjpm` 与 `LSPServer`，详见 [编译器插件（`cjcj.plugin`）](../compile_and_build/compiler_plugin.md)）。
- **编译诊断与增量编译**：用 `--opt-remarks` 查看优化决策，用 `--diagnostic-format=json` 获取源码字节范围与结构化修复建议。增量编译时，若导入包的签名与导出函数体哈希均未变化，编译器可提前截止依赖检查，详见 [编译选项](../Appendix/compile_options.md)与 [.cjo 产物说明](../Appendix/cjo_artifacts.md)。
- **LLVM 23.1.8 最小侵入式后端与系统级代码生成**：基于 LLVM 23.1.8 与 Opaque Pointers 构建，将仓颉专用优化与安全点 Pass 解耦为独立的 `llvm_passes` 插件/归档架构；支持内联汇编语法 `asm(...)` 与 `globalAsm(...)`（带 ZGC 寄存器类型安全检查）、`--freestanding` 裸机无运行时编译模式、`@RuntimeFn` 函数体静态证明 `gc-leaf` 降级、裸 `CPointer` C11 原子与内存栅栏内建，以及稳定版 `--target-cpu`（含 `native` / `-mcpu` / `-march`）、`--target-features`、`--fwhole-program-devirt`（ThinLTO 类/接口去虚化）与 AutoFDO（详见 [LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md) 与 [仓颉-C 互操作](../FFI/cangjie-c.md)）。
- **分代并发 ZGC、全平台统一 M:N 调度与原生异步网络栈（`cjcj-runtime`）**：独立零 C++ 纯仓颉自举运行时 `cjcj-runtime`（14 个 `--freestanding` 分层包）覆盖全部原生与 Wasm32 目标；全部 11 个原生目标统一运行在 M:N 轻线程调度器与原生异步网络栈（Linux 默认共享边缘触发 `epoll` + 可选 `io_uring`、macOS/iOS `kqueue`、Windows 重叠 Winsock IOCP）上，支持挂起轻线程栈并发扫描、无锁对象迁移与 O(1) 分级页缓存（详见 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md) 与 [网络编程概述](../Net/net_overview.md)）。
- **实验性局部内存管理（Local Mode）**：支持所有原生目标（含交叉编译到 OpenHarmony），遵循模态类型规范 `feature/modal-type`，可将不逃逸的临时对象分配在函数的局部区域中以降低 GC 压力（详见 [局部内存管理（Local Mode）](../local_mode/local_mode.md)）。
- **WebAssembly (Wasm32) 四大目标与浏览器端编译器 SDK**：覆盖 `wasm32-wasi`（内置 37 个 `std.*` 包，配合独立 `stdx` 扩展包支持 23 个 `stdx.*` 包）、`wasm32-wasip2`（WASI 0.2 组件模型，内置 38 个 `std.*` 包，配合独立 `stdx` 扩展包支持 25 个 `stdx.*` 包）、`wasm32-wasip3`（WASI 0.3 异步组件模型，内置 `waitable-set` 异步挂起运行时与 38 个 `std.*` 包，其中 `std.net` 直连 `wasi:sockets@0.3.0`，配合独立 `stdx` 扩展包支持 25 个 `stdx.*` 包及直连 `wasi:http@0.3.0` 的 `stdx.net.http`）以及由 JavaScript 通过 `cj.*` 宿主 ABI 直接驱动的 `wasm32-js`（内置 36 个 `std.*` 包，配合独立 `stdx` 扩展包支持 20 个 `stdx.*` 包，含 `@JS` / `@JSExport` 宿主互操作、多栈并发 JSPI `--experimental --wasm-stack-switching` 与无文件系统 `std.unittest`）；同时提供纯 ESM **浏览器端双模式编译器 SDK**（`cjcj-v<version>-wasm32-js-browser-sdk.tar.gz`，支持 `fast` 单模块快编与 `llvm` 完整 `std.*` + LLVM 23 `-O2/-Oz` + `wasm-ld` 浏览器内直接编译运行，详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)）。
- **轻量分发、自包含运行库与异步 `LSPServer`**：默认采用 LLD 链接器，运行时与标准库（`std.*`）均自包含且不依赖外部安全缓冲库；`cjdb` 基于 LLDB 23 并随 SDK 打包独立 Python 3.11 运行时；`LSPServer` 采用纯仓颉非阻塞后台异步分析管线，支持增量包缓存、错误恢复与插件实时诊断/QuickFix。

---

## 全平台支持矩阵（5 宿主 / 15 目标 + 浏览器编译器 SDK）

每个正式版本均在 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 提供 **5 个宿主 SDK**、**10 个交叉编译整合包**（合计 15 个平台包）、**6 个独立 `stdx` 扩展库**（5 个原生宿主平台 + 1 个平台无关 `cjcj-stdx-<version>-wasm.zip`）以及独立的**浏览器端 Wasm 编译器 SDK**（`cjcj-v<version>-wasm32-js-browser-sdk.tar.gz`），所有归档均附带同名 `.sha256` 校验文件：

| 宿主平台 | 宿主目标 Triple | 发布归档 | 内置交叉目标 | 独立 `stdx` |
|---|---|---|---|---|
| **Linux x64** | `x86_64-unknown-linux-gnu` | `cjcj-<version>-linux-x64.tar.gz` | `windows-x64` | `cjcj-stdx-<version>-linux-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-<version>-linux-x64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-<version>-linux-x64-ohos.tar.gz` | `ohos-aarch64`、`ohos-x86_64`、`windows-x64` | — |
| ↳ Wasm 整合包 | — | `cjcj-<version>-linux-x64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3`、`wasm32-js` | `cjcj-stdx-<version>-wasm.zip` |
| **Linux aarch64** | `aarch64-unknown-linux-gnu` | `cjcj-<version>-linux-aarch64.tar.gz` | `windows-x64` | `cjcj-stdx-<version>-linux-aarch64.zip` |
| **macOS Apple Silicon** | `aarch64-apple-darwin` | `cjcj-<version>-darwin-arm64.tar.gz` | — | `cjcj-stdx-<version>-darwin-arm64.zip` |
| ↳ iOS 整合包 | — | `cjcj-<version>-darwin-arm64-ios.tar.gz` | `ios-aarch64`、`ios-simulator-aarch64`、`ios-simulator-x86_64` | — |
| ↳ Android 整合包 | — | `cjcj-<version>-darwin-arm64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-<version>-darwin-arm64-ohos.tar.gz` | `ohos-aarch64` | — |
| ↳ Wasm 整合包 | — | `cjcj-<version>-darwin-arm64-wasm.tar.gz` | `wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3`、`wasm32-js` | `cjcj-stdx-<version>-wasm.zip` |
| **macOS Intel** | `x86_64-apple-darwin` | `cjcj-<version>-darwin-x64.tar.gz` | — | `cjcj-stdx-<version>-darwin-x64.zip` |
| **Windows x64** | `x86_64-w64-mingw32` | `cjcj-<version>-windows-x64.zip` | — | `cjcj-stdx-<version>-windows-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-<version>-windows-x64-android.zip` | `android-aarch64`、`linux-x64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-<version>-windows-x64-ohos.zip` | `ohos-aarch64`、`ohos-x86_64` | — |
| ↳ Wasm 整合包 | — | `cjcj-<version>-windows-x64-wasm.zip` | `wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3`、`wasm32-js` | `cjcj-stdx-<version>-wasm.zip` |
| **Browser (ESM / Wasm)** | `wasm32-unknown-js` | `cjcj-v<version>-wasm32-js-browser-sdk.tar.gz` | 浏览器内直接编译并运行 `wasm32-js`（`fast` + `llvm` 双模式） | — |

---

## 与 C++ 参考实现的架构对照

| 维度 | `cjcj` | C++ 参考实现（cjc） |
|---|---|---|
| **编译器实现** | 仓颉语言全自举（20 个仓颉包，Pure-Arena 内存管理与并行前中后端） | C++ 实现 |
| **编译器插件** | 开放 `cjcj.plugin` 多阶段 SDK（原生动态库 / 沙箱化 WASI Wasm + `cjpm` / `LSPServer` 集成） | 无公开多阶段插件 SDK |
| **LLVM 后端版本** | **LLVM 23.1.8**（Opaque Pointers + 独立 `llvm_passes` 插件 + ELF `SHF_LINK_ORDER` 元数据回收） | LLVM 15 |
| **运行时与异步网络** | 全平台零 C++ 纯仓颉自举运行时 **`cjcj-runtime`**（分代并发 ZGC + 统一 M:N 轻线程调度 + `epoll`/`io_uring`/`kqueue`/IOCP + `--runtime-abi=cangjie`） | C/C++ 运行时与 GC |
| **底层与裸机能力** | 支持内联汇编表达式 `asm(...)` 与顶层汇编声明 `globalAsm(...)`（带 ZGC 类型守卫）、`--freestanding` 无运行时编译、`@RuntimeFn` `gc-leaf` 证明与裸 `CPointer` C11 原子内建 | 仅通过外部 C / 汇编文件互操作 |
| **Local Mode** | 所有原生目标均支持并行类型检查、降级与栈/区域分配，遵循模态类型规范 `feature/modal-type` | 仅特定实验分支/受限平台 |
| **WebAssembly** | 支持 `wasm32-wasi`、`wasm32-wasip2`（WASI 0.2）、`wasm32-wasip3`（WASI 0.3 异步组件 + `wasi:sockets`/`wasi:http` 0.3）与 `wasm32-js`，并提供浏览器内双模式编译器 SDK（`cjc-browser-sdk.mjs`） | 无内置 Wasm32 后端 |
| **优化与代码生成** | 分片分级优化、CHIR + LLVM 双层 PEA、类/`Option`/嵌套结构体 SROA、3 指令内联 ZGC 读屏障、ThinLTO 类/接口 WPD（`--fwhole-program-devirt`）、AutoFDO、`-Os`/`-Oz`、`--target-cpu`、`--target-features` | 标准优化管线 |
| **调试器 (`cjdb`)** | 基于 **LLDB 23**，随包内置独立 Python 3.11（不依赖系统 Python 3.11） | 基于旧版 LLDB，依赖系统 Python 3.11 |
| **链接与外部依赖** | 默认 LLD + `--gc-sections`，运行时与标准库自包含（无外部 `libboundscheck` 依赖） | 依赖外部 `libboundscheck` |
| **编译剖析与自检** | 支持 Chrome Tracing `--time-trace`、`CJCJ_VERIFY_IR=1` 校验与 `gc_opt_differential` 差分测试 | 无内置 `cj-ir-verify` |

---

## 组件仓库一览

以下仓库分别维护工具链、配套库、验证套件和文档。复现指定版本的构建时，请使用该版本主仓 `build/pins.json` 锁定的提交。

- **[cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)** — 仓颉自举编译器本体、独立 `llvm_passes`、浏览器编译器 SDK 与跨平台构建/发布编排
- **[cjcj-dev/cjcj-llvm](https://github.com/cjcj-dev/cjcj-llvm)** — LLVM 23.1.8 后端与仓颉安全点/栈图/屏障消除补丁
- **[cjcj-dev/cjcj-std](https://github.com/cjcj-dev/cjcj-std)**：独立标准库 `std.*`，源码位于仓库根目录下的 [`libs/std/`](https://github.com/cjcj-dev/cjcj-std/tree/master/libs/std)
- **[cjcj-dev/cjcj-runtime](https://github.com/cjcj-dev/cjcj-runtime)** — 全平台零 C++ 纯仓颉自举运行时（`rt_asm`、`rt_sys`、`rt_mem`、`rt_obj`、`rt_sync`、`rt_zgc`、`rt_zgc_cycle`、`rt_eh`、`rt_loader`、`rt_sched`、`rt_net`、`rt_api`、`rt_diag`、`rt_wasm`）
- **[cjcj-dev/cjcj-stdx](https://github.com/cjcj-dev/cjcj-stdx)**：独立扩展库 `stdx.*`，源码位于 [`src/stdx/`](https://github.com/cjcj-dev/cjcj-stdx/tree/master/src/stdx)（HTTP / TLS / JSON / Crypto / Fuzz 等）
- **[cjcj-dev/cjcj-tools](https://github.com/cjcj-dev/cjcj-tools)** — `cjpm`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle`
- **[cjcj-dev/cjcj-libs](https://github.com/cjcj-dev/cjcj-libs)**：用于 [build.cj](../../tools/cmd-tools/cjpm_build_script.html) 的[构建脚本库](../../tools/cmd-tools/cjcj_libs.html)
- **[cjcj-dev/cjcj-formal](https://github.com/cjcj-dev/cjcj-formal)**：跨仓库形式化验证、ABI 检查与源码覆盖率报告
- **[cjcj-dev/cjcj-docs](https://github.com/cjcj-dev/cjcj-docs)** — 本文档站点源码

参与库开发时，检出相应仓库的 `master` 分支，使用与源码匹配的 SDK，在包含 `cjpm.toml` 和 `build.cj` 的仓库根目录执行 `cjpm build`。例如：

```bash
git clone --branch master https://github.com/cjcj-dev/cjcj-std.git
cd cjcj-std
node scripts/check-public-api.mjs
cjpm build
```

应用项目通常直接使用 SDK 自带的 `std`。需要从源码引入 `stdx` 时，请参阅[扩展库源码集成指南](../../api/stdx/source_code_dependency.html)。

---

## 下一步

- 安装与上手：通过 [`cjv`](https://github.com/Zxilly/cjv) 或归档安装工具链（见 [安装与环境配置](./install.md)），然后完成 [运行第一个仓颉程序](./hello_world.md)。
- 运行时与构建专题：按需查阅 [编译器插件（`cjcj.plugin`）](../compile_and_build/compiler_plugin.md)、[局部内存管理（Local Mode）](../local_mode/local_mode.md)、[分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)、[网络编程概述](../Net/net_overview.md)、[LLVM 23 后端与编译优化](../compile_and_build/llvm23_opt.md)、[仓颉-C 互操作（含 `asm(...)` 与 `--freestanding`）](../FFI/cangjie-c.md)、[交叉编译](../compile_and_build/cross_compilation.md) 与 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)。
- 版本历史：见 [版本变更日志](../Appendix/changelog.md)。
