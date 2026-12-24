# `cjc` 使用

`cjc` 是仓颉编程语言的编译命令，在 `cjcj` 工具链中由纯仓颉语言自举实现，驱动 **LLVM 23.1.8** 进程内代码生成与默认 LLD 链接器，提供丰富的编译、优化、交叉编译与诊断选项。本章介绍 `cjc` 的基本使用方法。

> **进阶能力索引**
>
> 除常规编译选项外，`cjc` 还支持：
> - `-O2` / `-O3` / `-Os` / `-Oz`、ThinLTO（含 WPD 全程序去虚化）、`--target-cpu`、`--time-trace`、代码混淆、Sanitizer 与 `CJCJ_VERIFY_IR=1` 校验：详见 [LLVM 23 后端与编译优化](./llvm23_opt.md)；
> - 实验性 Local Mode（`--experimental --enable-local-mode`）：详见 [局部内存管理（Local Mode）](../local_mode/local_mode.md)；
> - Android / OpenHarmony / iOS / Windows 交叉编译：详见 [交叉编译](./cross_compilation.md)；
> - WebAssembly 后端（`--target=wasm32-wasi`、`--wasm-threads` / `--wasm-tail-call` / `--wasm-relaxed-simd`）：详见 [WebAssembly (Wasm32) 开发指南](./wasm32.md)。

`cjc-frontend`（仓颉前端编译器）会随 `cjc` 一起通过 SDK 提供，能够将仓颉源码编译至中间表示（`LLVM IR`）。`cjc-frontend` 仅执行前端编译并在生成 IR 后中止；日常开发与发布构建应始终优先使用 `cjc`，由其自动完成前端编译、LLVM 优化与链接全过程。

## `cjc` 基本使用方法

关于完整编译选项说明，请查阅附录 [`cjc` 编译选项](../Appendix/compile_options.md) 章节。

`cjc` 的基本调用方式如下：

```shell
cjc [option] file...
```

假如有一个名为 `hello.cj` 的仓颉文件：

<!-- run -->

```cangjie
main() {
    println("Hello, World!")
}
```

可以使用以下命令来编译此文件：

```shell
$ cjc hello.cj
```

此时工作目录下会新增可执行文件 `main`（Windows 下为 `main.exe`）。`cjc` 默认将给定源代码文件编译为可执行文件并命名为 `main`；通过 `-o`、`-O2`、`-p`、`--output-type` 等选项可以进一步控制输出文件名、优化级别、整包编译以及库文件产物类型。
