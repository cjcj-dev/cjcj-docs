# NOTICE & Upstream Attribution

This documentation repository (`cjcj-dev/cjcj-docs`) includes and adapts material from the official Cangjie documentation repository:

- **Upstream Repository**: https://github.com/cangjielanguage/cangjie_docs
- **Imported Baseline (`src/dev-guide/`, `src/tools/`)**: `dev` branch (`fe79727012c5a7625836fa413991b7af005a0a8c`)
- **Reference for Modal Type / Local Mode (`src/cjcj/local_mode.md`)**: `feature/modal-type` branch (`d209122be06e6c3e82fe6418cce5db282e3673ed`)
- **Upstream Copyright**: Copyright (c) Huawei Technologies Co., Ltd. 2025. All rights reserved.
- **Upstream License**: Creative Commons Attribution 4.0 International (CC BY 4.0), full text preserved in [`LICENSE`](LICENSE).

## Modifications Made by `cjcj-dev`

1. Organized the Chinese developer guide (`src/dev-guide/`) and CLI tool manuals (`src/tools/`) into an mdBook site (`book.toml`, `src/SUMMARY.md`).
2. Normalized internal relative links where necessary so all chapters build cleanly with `mdbook build`.
3. Added `cjcj`-specific notes in `src/tools/` where `cjcj` toolchain behavior differs from the official C++ SDK (e.g., `cjdb` built on LLDB 23, self-hosted `cjc` options, bundled `cjbind` / `cjcompat`).
4. Authored original `cjcj` documentation in `src/cjcj/` covering `cjcj` architecture, installation, Local Mode, Generational ZGC, LLVM 23 optimizations, WebAssembly (Wasm32), cross-compilation, and release changelogs.
