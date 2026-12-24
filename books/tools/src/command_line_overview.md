# 工具链使用指南

仓颉语言为开发者提供了丰富的命令行工具以及语言服务器工具，涵盖项目管理、命令行调试、代码格式化、静态检查、覆盖率统计、性能分析与跨语言绑定生成等功能。完成 [安装与环境配置](../guide/first_understanding/install.html) 后，即可直接通过命令行调用以下全套工具。

> **配套手册导航**
>
> - **[开发指南](../guide/)**：仓颉语言语法、类型系统、并发、宏、FFI，以及 `cjcj` 安装、Local Mode、ZGC、LLVM 23 优化与 Wasm32 开发指南。
> - **[API 参考手册](../api/)**：完整 `std`（40 个包）与 `stdx`（31 个包）中文 API 参考。

> **`cjcj v0.0.6` 工具链特性一览**
>
> `cjcj` SDK 随包提供纯仓颉自举 `cjc` 编译器与完整开发者工具集，除本手册详述的 `cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`hle`、`LSPServer`、`chir-dis`、`cjtrace-recover` 外，还包括以下针对 `cjcj v0.0.6` 的增强：
> - **`cjdb` 基于 LLDB 23 + 内置 Python 3.11**：全面升级至 LLVM / LLDB 23.1.8，随 SDK 打包独立 Python 3.11 运行时与可重定位 RPATH（Linux 使用 `$ORIGIN/../lib`），全平台开箱即用。
> - **默认 LLD 链接器与零 `libboundscheck` 依赖**：`cjc` 与 `cjpm` 默认采用 LLD 链接器并移除外部 `libboundscheck` 运行时依赖，简化构建与分发。
> - **Wasm32 与 Local Mode 工具链协同**：`cjpm` 支持通过 `--target=wasm32-wasi` / `--target=wasm32-js` 搭配 `cjcj-stdx-0.0.6-wasm.zip` 构建 WebAssembly 工程（详见 [WebAssembly (Wasm32) 开发指南](../guide/compile_and_build/wasm32.html)），并在原生目标支持传入 `--experimental --enable-local-mode` 与 `--local-mode-api`（详见 [局部内存管理（Local Mode）](../guide/local_mode/local_mode.html)）。
> - **内置 `cjbind` 与 `cjcompat`**：`cjcj` 发布包额外集成 `cjbind`（C 头文件到仓颉 FFI 绑定自动生成工具）与 `cjcompat`（包二进制/源码兼容性检查工具）。
> - **自举 `cjc` 扩展选项**：支持 `--time-trace`、`--target-cpu`、`--enable-local-mode`、`--target=wasm32-wasi`、`--wasm-*` 及 `CJCJ_VERIFY_IR=1` 等增强能力，详见 [LLVM 23 后端与编译优化](../guide/compile_and_build/llvm23_opt.html)。
