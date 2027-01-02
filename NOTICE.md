# NOTICE & Upstream Attribution

This documentation repository (`cjcj-dev/cjcj-docs`) includes and adapts material from the official Cangjie documentation repositories:

- **Developer Guide & Toolchain Manuals (`books/guide/src/`, `books/tools/src/`)**:
  - Upstream Repository: https://github.com/cangjielanguage/cangjie_docs
  - Imported Baseline: `dev` branch (`fe79727012c5a7625836fa413991b7af005a0a8c`)
  - Reference for Modal Type / Local Mode (`books/guide/src/local_mode/local_mode.md`): `feature/modal-type` branch (`d209122be06e6c3e82fe6418cce5db282e3673ed`)
- **Standard Library API Reference (`books/api/src/std/`)**:
  - Upstream Source: `cangjie_runtime/stdlib/doc` (40 `std` packages, Chinese API documentation)
- **Extended Library API Reference (`books/api/src/stdx/`)**:
  - Upstream Source: `cangjie_stdx/doc` (31 `stdx` packages, Chinese API documentation)
- **Upstream Copyright**: Copyright (c) Huawei Technologies Co., Ltd. 2025. All rights reserved.
- **Upstream License**: Creative Commons Attribution 4.0 International (CC BY 4.0), full text preserved in [`LICENSE`](LICENSE).

## Modifications Made by `cjcj-dev`

1. Organized the Chinese documentation into the official three-book architecture (`books/guide/`, `books/api/`, `books/tools/`) with a unified portal landing page (`portal/index.html`), shared cross-book top navigation bar (`theme/book-switcher.{css,js}`), and unified build script (`scripts/build-all.sh`).
2. Normalized internal and cross-book relative links so all three mdBooks build cleanly with `mdbook v0.5.4` with zero broken links.
3. Updated installation (highlighting `cjv` as the primary toolchain manager alongside manual archive installation), cross-compilation, runtime deployment, `cjc`, `cjpm`, `cjdb`, `LSPServer`, and runtime environment documentation so all books reflect the `cjcj` self-hosted toolchain consistently (LLVM / LLDB 23.1.8, bundled Python 3.11, default LLD linker, self-contained runtime and stdlib without external `libboundscheck`, `cjbind` / `cjcompat`, `build.cj` / `cjcj-libs`, Wasm32 `std`/`stdx` support, native Local Mode).
4. Authored and integrated `cjcj` documentation covering `cjcj` architecture, installation, compiler plugins (`books/guide/src/compile_and_build/compiler_plugin.md`), Local Mode (`books/guide/src/local_mode/local_mode.md`), Generational ZGC (`books/guide/src/concurrency/zgc_runtime.md`), LLVM 23 optimizations (`books/guide/src/compile_and_build/llvm23_opt.md`), WebAssembly Wasm32 (`books/guide/src/compile_and_build/wasm32.md`), Wasm/JS interop (`books/guide/src/FFI/cangjie-wasm-js.md`), cross-compilation (`books/guide/src/compile_and_build/cross_compilation.md`), build scripts (`books/tools/src/cmd-tools/cjpm_build_script.md`, `books/tools/src/cmd-tools/cjcj_libs.md`), and release changelogs (`books/guide/src/Appendix/changelog.md`).
