# NOTICE & Upstream Attribution

This documentation repository (`cjcj-dev/cjcj-docs`) includes and adapts material from the official Cangjie documentation repository:

- **Upstream Repository**: https://github.com/cangjielanguage/cangjie_docs
- **Imported Baseline (`src/dev-guide/`, `src/tools/`)**: `dev` branch (`fe79727012c5a7625836fa413991b7af005a0a8c`)
- **Reference for Modal Type / Local Mode (`src/dev-guide/local_mode/local_mode.md`)**: `feature/modal-type` branch (`d209122be06e6c3e82fe6418cce5db282e3673ed`)
- **Upstream Copyright**: Copyright (c) Huawei Technologies Co., Ltd. 2025. All rights reserved.
- **Upstream License**: Creative Commons Attribution 4.0 International (CC BY 4.0), full text preserved in [`LICENSE`](LICENSE).

## Modifications Made by `cjcj-dev`

1. Organized the Chinese developer guide (`src/dev-guide/`) and CLI tool manuals (`src/tools/`) into a single unified mdBook site (`book.toml`, `src/SUMMARY.md`).
2. Normalized internal relative links where necessary so all chapters build cleanly with `mdbook build`.
3. Updated installation, cross-compilation, runtime deployment, `cjc`, `cjdb`, and runtime environment documentation so the book reflects the `cjcj` self-hosted toolchain consistently (LLVM / LLDB 23.1.8, bundled Python 3.11, zero `libboundscheck`, `cjbind` / `cjcompat`).
4. Authored and integrated `cjcj` documentation covering `cjcj` architecture, installation, Local Mode (`src/dev-guide/local_mode/local_mode.md`), Generational ZGC (`src/dev-guide/concurrency/zgc_runtime.md`), LLVM 23 optimizations (`src/dev-guide/compile_and_build/llvm23_opt.md`), WebAssembly Wasm32 (`src/dev-guide/compile_and_build/wasm32.md`), cross-compilation (`src/dev-guide/compile_and_build/cross_compilation.md`), and release changelogs (`src/dev-guide/Appendix/changelog.md`).
