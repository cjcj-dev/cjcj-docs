# 工具链使用指南

仓颉语言提供一套命令行开发工具以及语言服务器工具，覆盖项目管理、调试、格式化、静态检查、覆盖率统计、性能分析与跨语言绑定生成等开发环节。完成 [安装与环境配置](../guide/first_understanding/install.html) 后，即可在命令行中调用本手册介绍的各项工具。

## `cjcj` 工具链说明

`cjcj` SDK 随包分发纯仓颉自举 `cjc` 编译器及完整工具集，涵盖 `cjpm`、`cjdb`、`cjfmt`、`cjlint`、`cjhead`、`cjcov`、`cjprof`、`hle`、`LSPServer`、`chir-dis`、`cjtrace-recover`、`cjbind` 与 `cjcompat`。`cjcj` 工具链的核心实现特性如下：

- **`cjdb` 基于 LLDB 23 并内置 Python 3.11**：升级至 LLVM / LLDB 23.1.8，随 SDK 打包独立 Python 3.11 运行时并配置可重定位 RPATH（Linux 使用 `$ORIGIN/../lib`），无需依赖宿主系统的 Python 3.11。
- **默认使用 LLD 链接器并移除 `libboundscheck` 依赖**：`cjc` 与 `cjpm` 默认采用 LLD 链接，运行时不再依赖外部 `libboundscheck`。
- **Wasm32 支持**：`cjpm` 支持通过 `--target=wasm32-wasi`、`--target=wasm32-wasip2`（WASI 0.2 组件）、`--target=wasm32-wasip3`（WASI 0.3 异步组件）与 `--target=wasm32-js` 搭配 `cjcj-stdx-0.0.10-wasm.zip` 构建 WebAssembly 工程（见 [WebAssembly (Wasm32) 开发指南](../guide/compile_and_build/wasm32.html)）。
- 原生目标可通过 `--experimental --enable-local-mode` 启用[局部内存管理（Local Mode）](../guide/local_mode/local_mode.html)，包括交叉编译到 OpenHarmony 的场景。库中的条件编译开关 `--cfg "local_mode_api=on"` 按需设置。
- **随包集成 `cjbind`（`v0.4.0`）与 `cjcompat`**：包含 C 头文件到仓颉 FFI 绑定生成工具 `cjbind` 与包兼容性检查工具 `cjcompat`。
- **`cjc` 扩展选项**：支持 `--time-trace`、`--target-cpu`、`--target-features`、`--freestanding`、`--runtime-abi=cangjie`、`--enable-local-mode`、`--target=wasm32-wasi` / `wasm32-wasip2` / `wasm32-wasip3` / `wasm32-js`、`--wasm-*` 及 `CJCJ_VERIFY_IR=1` 等选项，详见 [LLVM 23 后端与编译优化](../guide/compile_and_build/llvm23_opt.html)。

## 构建项目与本地库

用 [cjpm](cmd-tools/cjpm_manual.md) 管理模块、依赖与工作空间。需要生成文件或链接 C/C++ 库时，先用 [build.cj 构建脚本](cmd-tools/cjpm_build_script.md) 跑通一个最小项目，再按任务选择 [cjcj-libs 构建脚本库](cmd-tools/cjcj_libs.md)。

## 查看工作区与检查改动

- 用 [`cjpm map`](cmd-tools/cjpm_manual.md#map) 查看文件、包依赖和符号索引，用 [`cjpm show`](cmd-tools/cjpm_manual.md#show) 查询签名与可能的调用位置。
- 用 [`cjlint --ratchet-diff`](cmd-tools/cjlint_manual.md#增量检查) 按 Git 改动行筛选问题。与既有 JSON 报告比较时，使用 `--baseline`。
- 用 [`cjc --opt-remarks`](../guide/Appendix/compile_options.html#--opt-remarkspath) 查看优化报告。编辑器和脚本可通过 `--diagnostic-format=json` 读取 JSON 诊断 v2。

## 工具链输出语言

支持命令行参数的工具使用 `--lang=<auto|zh|en>`（也可写作 `--lang <auto|zh|en>`）选择终端语言，例如 `cjpm --lang=zh build`、`cjfmt --lang=en -f main.cj`。显式参数优先于环境变量；`auto` 按 `CJCJ_LANG`、`LC_ALL`、`LC_MESSAGES`、`LANG` 的顺序检测 `zh` 或 `en`，Windows 再使用 UI 语言，无法判断时回退到英文。

语言设置只影响终端标签、帮助和诊断文本。JSON、CSV、XML、LSP 消息等机器可读协议的字段名和枚举值保持稳定，其中诊断的 `severity` 不翻译。`--` 结束选项解析，后续参数作为输入或透传参数处理。
