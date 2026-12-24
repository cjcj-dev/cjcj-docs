# cjcj 仓颉文档 (`cjcj-docs`)

本仓库是 **[cjcj](https://github.com/cjcj-dev/cjcj)** 项目的中文文档站点源码，基于 [mdBook](https://rust-lang.github.io/mdBook/) 构建。站点对齐官方仓颉文档的**三册核心架构**，将 **`cjcj v0.0.6` 自举工具链与增强特性文档** 与上游仓颉开发指南、标准库/扩展库 API 文档及工具链手册整合为统一的中文文档门户。

## 三册文档架构

```text
portal/index.html             统一中文门户首页（部署至 site/index.html）
theme/                        跨册共享样式与顶部手册切换导航栏（custom.css / book-switcher.{css,js}）
scripts/build-all.sh          一键构建全部三册 mdBook 与门户至 ./site/
.github/workflows/deploy.yml  GitHub Actions 构建并发布到 EdgeOne Makers
books/
  guide/                      【手册 1】仓颉 (cjcj) 开发指南（语言核心 + cjv 安装、Local Mode、分代并发 ZGC、LLVM 23、Wasm32、交叉编译与变更日志）
  api/                        【手册 2】仓颉 (cjcj) API 参考手册（std 40 包 + stdx 31 包完整中文 API 文档，共 420 章节）
  tools/                      【手册 3】仓颉 (cjcj) 工具指南（cjpm、cjdb (LLDB 23)、cjfmt、cjlint、cjcov、cjprof、HLE、LSPServer 等 13 章节）
LICENSE                       CC BY 4.0 许可协议（源自上游仓颉文档）
NOTICE.md                     上游署名与衍生说明
```

## 发布

推送到 `main` 时，GitHub Actions 会构建三册手册和门户，将 `site/` 上传至 EdgeOne Makers，并校验[线上站点](https://cjcj.zxilly.com/)的提交版本和页面内容。手动运行工作流时也需选择 `main`。

仓库的 Actions 变量 `EDGEONE_PROJECT_ID` 指定生产项目，密钥 `EDGEONE_API_TOKEN` 使用该项目所属租户的 Makers 子令牌。

## 本地构建与预览

安装 [mdBook](https://github.com/rust-lang/mdBook/releases)（推荐 `v0.5.4`）后，在仓库根目录执行：

```bash
# 构建完整三册站点与门户首页至 ./site/ 并启动本地预览（http://localhost:8000）
bash scripts/build-all.sh && python3 -m http.server -d site 8000
```

如需单独热重载预览某一册手册，也可直接运行：

```bash
mdbook serve books/guide --open
mdbook serve books/api --open
mdbook serve books/tools --open
```

## 上游署名与许可

- `books/guide/` 与 `books/tools/` 中源自官方 [cangjielanguage/cangjie_docs](https://github.com/cangjielanguage/cangjie_docs) 仓库的章节，以及 `books/api/` 中源自官方仓颉标准库文档（`cangjie_runtime/stdlib/doc`）与扩展库文档（`cangjie_stdx/doc`）的 API 手册，均遵循 **Creative Commons Attribution 4.0 International (CC BY 4.0)** 协议发布，版权归华为技术有限公司所有（详见 [LICENSE](LICENSE)、[COPYRIGHT](COPYRIGHT) 与 [NOTICE.md](NOTICE.md)）。
- 融合进统一章节体系的 `cjcj` 简介、`cjv` 与归档安装、Local Mode、分代并发 ZGC、LLVM 23 后端优化、交叉编译、WebAssembly (Wasm32)、API 多平台说明与版本变更日志由 `cjcj-dev` 针对 `cjcj` 自举工具链编写与维护，其中 Local Mode 章节同时参考了上游 `feature/modal-type` 分支的模态类型规范。
- `cjcj` 编译器与运行时代码本身遵循 **Apache-2.0 with Runtime Library Exception** 开源协议，详见 [cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)。
