# 包兼容性检查工具

## 功能简介

`cjcompat`（Cangjie Compatible）比较同一仓颉库两个版本的 `.cjo` 文件，检查 API 与 ABI 兼容性变化。它面向库发布前的接口演进检查，不替代源码编译或链接测试。

## 使用说明

```text
Usage:
  cjcompat --old <old.cjo> --new <new.cjo> [--api] [--abi] [--import-path <path>]

Options:
  -h, --help                 Show this help.
  --old <value>              Path to the old library .cjo file.
  --new <value>              Path to the new library .cjo file.
  --import-path <value>      Add a .cjo search path.
  --api                      Check API compatibility rules.
  --abi                      Check ABI compatibility rules.
  --lang=<auto|zh|en>        Select terminal language.
```

未指定 `--api` 或 `--abi` 时同时检查两类规则。依赖包无法加载时，使用 `CANGJIE_PATH` 或 `--import-path` 补充 `.cjo` 搜索路径。

`--lang=<auto|zh|en>` 也可写作 `--lang <auto|zh|en>`。显式参数优先于 `CJCJ_LANG`、`LC_ALL`、`LC_MESSAGES`、`LANG`；`auto` 在 Windows 上使用 UI 语言作为后备，无法判断时使用英文。兼容性结果中的 API/ABI 标签、规则编号和机器可读字段保持稳定。`--` 后的内容不再解析为 `cjcompat` 选项。

## v0.0.8 语法与目标

`cjcompat` 使用 v0.0.8 的 `.cjo` 解析规则，能够处理包含内联汇编表达式 `asm(...)`、顶层汇编声明 `globalAsm(...)`、`@RuntimeFn`、`@JS[...]`、`@C[align]` 与 `@local` 等语法的库接口。WASI 0.2 与 0.3 组件目标对应的 `.cjo` 也按其编译目标元数据进行比较；检查仍以 API/ABI 兼容规则为准。
