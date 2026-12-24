# cjcj 仓颉文档 (`cjcj-docs`)

本仓库是 **[cjcj](https://github.com/cjcj-dev/cjcj)** 项目的中文文档站点源码，基于 [mdBook](https://rust-lang.github.io/mdBook/) 构建，将 **`cjcj` 自举工具链与增强特性文档** 与上游 **[cangjie_docs](https://github.com/cangjielanguage/cangjie_docs)** 的仓颉编程语言开发指南、工具链使用手册无缝融合为一本统一的中文手册。

## 目录结构

```text
book.toml                     mdBook 站点配置
theme/custom.css              中文排版、表格与提示框样式
.github/workflows/deploy.yml  GitHub Pages 自动构建与部署工作流
src/
  SUMMARY.md                  统一全站导航目录
  dev-guide/                  仓颉语言与 cjcj 核心文档（融合安装、Local Mode、分代并发 ZGC、LLVM 23 优化、交叉编译、Wasm32、部署与附录变更日志）
  tools/                      开发者命令行工具与 LSPServer 使用指南（含 LLDB 23 `cjdb` 与 `cjcj` 工具链说明）
LICENSE                       CC BY 4.0 许可协议（源自上游 cangjie_docs）
NOTICE.md                     上游署名与衍生说明
```

## 本地预览与构建

安装 [mdBook](https://github.com/rust-lang/mdBook/releases)（推荐 `v0.5.4` 或更高版本）后，在仓库根目录执行：

```bash
# 启动本地热重载预览服务器（默认 http://localhost:3000）
mdbook serve --open

# 生成静态站点至 ./book/
mdbook build
```

## 上游署名与许可

- 本站点 `src/dev-guide/` 与 `src/tools/` 中源自官方 [cangjielanguage/cangjie_docs](https://github.com/cangjielanguage/cangjie_docs) 仓库（`dev` 分支）的章节遵循 **Creative Commons Attribution 4.0 International (CC BY 4.0)** 协议发布，版权归华为技术有限公司所有（详见 [LICENSE](LICENSE)、[COPYRIGHT](COPYRIGHT) 与 [NOTICE.md](NOTICE.md)）。
- 融合进统一章节体系的 `cjcj` 简介、安装、Local Mode、分代并发 ZGC、LLVM 23 后端优化、交叉编译、WebAssembly (Wasm32) 与版本变更日志由 `cjcj-dev` 针对 `cjcj` 自举工具链编写与维护，其中 Local Mode 章节同时参考了上游 `feature/modal-type` 分支的模态类型规范。
- `cjcj` 编译器与运行时代码本身遵循 **Apache-2.0 with Runtime Library Exception** 开源协议，详见 [cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)。
