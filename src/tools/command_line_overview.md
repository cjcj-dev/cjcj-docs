# 工具使用指南

仓颉语言为开发者提供了丰富的命令行工具以及语言服务器工具，涵盖项目管理、命令行调试、代码格式化等功能。在成功安装仓颉工具链后，即可根据手册说明使用这些工具。仓颉工具链安装说明请参见 [cjcj 安装与环境配置](../cjcj/install.md) 与 [安装仓颉工具链](../dev-guide/first_understanding/install.md)。

> **cjcj 工具链说明**
>
> `cjcj` SDK 随包提供完整的自举 `cjc` 编译器与开发者工具集，除本部分列出的 `cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`hle`、`LSPServer`、`chir-dis`、`cjtrace-recover` 外，还包含以下 `cjcj` 专属改进：
> - **`cjdb` 基于 LLDB 23**：自 `v0.0.4` 起升级至 LLVM / LLDB 23.1.8，并内置独立 Python 3.11 运行时与正确配置的可重定位 RPATH，全平台开箱即用。
> - **内置 `cjbind` 与 `cjcompat`**：`cjcj` 发布包额外集成 `cjbind`（C 头文件到仓颉 FFI 绑定自动生成工具）与 `cjcompat`（包二进制/源码兼容性检查工具）。
> - **自举 `cjc` 扩展选项**：支持 `--time-trace`、`--target-cpu`、`--enable-local-mode`、`--target=wasm32-wasi`、`--wasm-*` 及 `CJCJ_VERIFY_IR=1` 等增强能力，详见 [LLVM 23 后端与编译优化](../cjcj/llvm23_opt.md)。

