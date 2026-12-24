# 工具链使用指南

仓颉语言为开发者提供了丰富的命令行工具以及语言服务器工具，涵盖项目管理、命令行调试、代码格式化、静态检查、覆盖率统计、性能分析与跨语言绑定生成等功能。完成 [安装与环境配置](../dev-guide/first_understanding/install.md) 后，即可直接通过命令行调用以下全套工具。

> **`cjcj` 工具链特性一览**
>
> `cjcj` SDK 随包提供纯仓颉自举 `cjc` 编译器与完整开发者工具集，除本章详述的 `cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`hle`、`LSPServer`、`chir-dis`、`cjtrace-recover` 外，还包括：
> - **`cjdb` 基于 LLDB 23**：自 `v0.0.4` 起升级至 LLVM / LLDB 23.1.8，并内置独立 Python 3.11 运行时与正确配置的可重定位 RPATH，全平台开箱即用。
> - **内置 `cjbind` 与 `cjcompat`**：`cjcj` 发布包额外集成 `cjbind`（C 头文件到仓颉 FFI 绑定自动生成工具）与 `cjcompat`（包二进制/源码兼容性检查工具）。
> - **自举 `cjc` 扩展选项**：支持 `--time-trace`、`--target-cpu`、`--enable-local-mode`、`--target=wasm32-wasi`、`--wasm-*` 及 `CJCJ_VERIFY_IR=1` 等增强能力，详见 [LLVM 23 后端与编译优化](../dev-guide/compile_and_build/llvm23_opt.md)。
