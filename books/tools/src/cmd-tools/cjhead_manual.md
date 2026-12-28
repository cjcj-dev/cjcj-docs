# 头文件生成工具

## 功能简介

`cjhead`（Cangjie Head）扫描仓颉源文件中的可导出声明，生成供 C/仓颉互操作与工具链使用的 `cj.d` 头文件。生成结果只包含符合导出规则的包、类型、函数、变量和宏声明。

## 使用说明

通过 `cjhead --help` 查看当前 SDK 的完整输入与输出选项。基本调用形式如下：

```shell
cjhead [options] <source-or-package>
```

`--lang=<auto|zh|en>`（或 `--lang <auto|zh|en>`）选择终端帮助、诊断和状态文本的语言。`auto` 按 `CJCJ_LANG`、`LC_ALL`、`LC_MESSAGES`、`LANG` 检测，Windows 使用 UI 语言作为后备，最后回退到英文。语言设置不改变生成的 `cj.d` 文件格式；`--` 后的参数按输入路径处理。

## v0.0.8 语法

v0.0.8 的头文件扫描器可以识别内联汇编表达式 `asm(...)`、顶层汇编声明 `globalAsm(...)`、`@RuntimeFn`、`@JS[...]`、`@C[align]` 与 `@local` 所在的源文件，并继续只按声明的可见性和导出规则生成头文件。内联汇编体不会被写入 `cj.d`。
