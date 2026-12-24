# cjcj 简介

**cjcj** 是一套使用仓颉语言从零自举实现的高性能仓颉编译器、**LLVM 23** 代码生成后端与**分代并发 ZGC** 运行时工具链。

它向上提供与官方仓颉高度一致的语言语义及完整开发者工具链（`cjc`、`cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`cjcompat`、`cjtrace-recover`、`LSPServer`、`hle`、`cjbind`），同时在底层引入了多项面向现代生产环境的架构升级：

- **纯仓颉自举编译器**：由 20 个核心仓颉包构成（`lex` → `parse` → `sema` → `chir` → `codegen` → `driver`），采用 Pure-Arena 内存管理、基于 Revision 的增量查询引擎与进程内 LLVM 降级管线。
- **LLVM 23.1.8 最小侵入式后端**：自 `v0.0.4` 起全面迁移至 LLVM 23.1.8 与 Opaque Pointers，仓颉专用优化与安全点 Pass 解耦为独立的 `llvm_passes` 插件/归档架构，便于持续跟进上游 LLVM 新特性。
- **分代并发 ZGC 运行时**：在 `cangjie-runtime` 中实现年轻代与老年代并发标记、并发转移、线程握手与写/读屏障协同，结合紧凑栈图与 fail-closed 栈图守卫（`v0.0.5`），兼顾亚毫秒级 STW 停顿与高并发吞吐。
- **全原生平台 Local Mode**：在所有非 Wasm 原生目标（Linux / macOS / Windows）上支持实验性模态类型（`@ local!`、`@ local?`、`@ ~local`、`Copyable`、`demode`、`exclave`），将不逃逸临时对象放入函数级 local region 以降低 GC 压力。
- **WebAssembly (Wasm32) 端到端支持**：内置 `wasm32-wasi`（及实验性 `wasm32-js`）工具链、`wasm-ld`、WASI sysroot、非移动精确 Mark-Sweep GC（`CJ_WASM_GOGC` 调优）与 JSPI 挂起支持。
- **开箱即用的轻量分发**：默认采用 LLD 链接器并移除 `libboundscheck` 外部依赖，`cjdb` 基于 LLDB 23 并随 SDK 打包独立 Python 3.11 运行时。

---

## v0.0.5 全平台支持矩阵（5 宿主 / 15 目标）

当前最新正式发布版本为 **`v0.0.5`**，每次发布均提供 **5 个宿主 SDK**、**10 个交叉编译整合包**（合计 15 个平台包）以及 **5 个独立 `stdx` 扩展库**（所有归档均附带同名 `.sha256` 校验文件）：

| 宿主平台 | 宿主目标 Triple | 发布归档 | 内置交叉目标 | 独立 `stdx` |
|---|---|---|---|---|
| **Linux x64** | `x86_64-unknown-linux-gnu` | `cjcj-0.0.5-linux-x64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.5-linux-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.5-linux-x64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.5-linux-x64-ohos.tar.gz` | `ohos-aarch64`、`ohos-x86_64`、`windows-x64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.5-linux-x64-wasm.tar.gz` | `wasm32-wasi` | — |
| **Linux aarch64** | `aarch64-unknown-linux-gnu` | `cjcj-0.0.5-linux-aarch64.tar.gz` | `windows-x64` | `cjcj-stdx-0.0.5-linux-aarch64.zip` |
| **macOS Apple Silicon** | `aarch64-apple-darwin` | `cjcj-0.0.5-darwin-arm64.tar.gz` | — | `cjcj-stdx-0.0.5-darwin-arm64.zip` |
| ↳ iOS 整合包 | — | `cjcj-0.0.5-darwin-arm64-ios.tar.gz` | `ios-aarch64`、`ios-simulator-aarch64`、`ios-simulator-x86_64` | — |
| ↳ Android 整合包 | — | `cjcj-0.0.5-darwin-arm64-android.tar.gz` | `android-aarch64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.5-darwin-arm64-ohos.tar.gz` | `ohos-aarch64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.5-darwin-arm64-wasm.tar.gz` | `wasm32-wasi` | — |
| **macOS Intel** | `x86_64-apple-darwin` | `cjcj-0.0.5-darwin-x64.tar.gz` | — | `cjcj-stdx-0.0.5-darwin-x64.zip` |
| **Windows x64** | `x86_64-w64-mingw32` | `cjcj-0.0.5-windows-x64.zip` | — | `cjcj-stdx-0.0.5-windows-x64.zip` |
| ↳ Android 整合包 | — | `cjcj-0.0.5-windows-x64-android.zip` | `android-aarch64`、`linux-x64` | — |
| ↳ OpenHarmony 整合包 | — | `cjcj-0.0.5-windows-x64-ohos.zip` | `ohos-aarch64`、`ohos-x86_64` | — |
| ↳ Wasm 整合包 | — | `cjcj-0.0.5-windows-x64-wasm.zip` | `wasm32-wasi` | — |

---

## 与官方仓颉工具链的关键差异

| 维度 | cjcj（v0.0.5） | 官方仓颉 SDK |
|---|---|---|
| **编译器实现** | 仓颉语言全自举（20 个仓颉包，Pure-Arena 内存管理） | C++ 实现 |
| **LLVM 后端版本** | **LLVM 23.1.8**（Opaque Pointers + 独立 `llvm_passes` 插件） | LLVM 15 |
| **垃圾回收器** | **分代并发 ZGC**（年轻代/老年代并发标记与转移、亚毫秒 STW、fail-closed 栈图守卫） | 并发复制/整理 GC |
| **Local Mode** | 全非 Wasm 原生平台（Linux / macOS / Windows）均支持降级与栈/区域分配 | 仅特定实验分支/受限平台 |
| **WebAssembly** | 内置 `wasm32-wasi`（含 `wasm-ld`、WASI sysroot、Wasm GC 与 JSPI 运行时） | 无内置 Wasm32 后端 |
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

## 文档阅读建议

- 首次使用 `cjcj`，请从 [安装与环境配置](./install.md) 开始。
- 需要了解 `cjcj` 的核心增强能力，可按需查阅 [Local Mode 模态类型](./local_mode.md)、[分代并发 ZGC 运行时](./zgc.md)、[LLVM 23 后端与编译优化](./llvm23_opt.md)、[WebAssembly (Wasm32) 开发指南](./wasm32.md) 与 [全平台交叉编译指南](./cross_compile.md)。
- 系统学习仓颉语法、类型系统、并发模型、宏与标准库，请阅读第二部分 **仓颉编程语言开发指南** 与第三部分 **工具链使用指南**。
