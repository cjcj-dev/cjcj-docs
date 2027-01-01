# cjcj 文档 (`cjcj-docs`)

本仓库是 **[cjcj](https://github.com/cjcj-dev/cjcj)** 项目的文档站点源码，基于 [mdBook](https://rust-lang.github.io/mdBook/) 构建。`cjcj` 是仓颉编程语言的自举实现，包含纯仓颉编写的编译器前端、LLVM 23 代码生成后端、分代并发 ZGC 与纯仓颉自举运行时（`cjcj-runtime`）。本文档站点包含**开发指南**、**API 参考手册**与**工具指南**三册核心内容及统一门户首页。

## 三册文档架构

```text
portal/index.html             统一中文门户首页（部署至 site/index.html）
theme/                        跨册共享样式与顶部手册切换导航栏（custom.css / book-switcher.{css,js}）
scripts/build-all.sh          构建三册 mdBook 与门户，默认输出至仓库目录旁的 <仓库目录名>-site/
scripts/check-links.py        校验构建后站点的全部内部链接与 #fragment 锚点
.github/workflows/deploy.yml  GitHub Actions 构建并发布到 EdgeOne Makers
books/
  guide/                      【手册 1】cjcj 开发指南（语言核心 + cjv 安装、Local Mode、分代并发 ZGC 与自举运行时、LLVM 23、内联汇编与 freestanding、Wasm32/WASI 0.3/浏览器编译器 SDK、交叉编译与变更日志）
  api/                        【手册 2】cjcj API 参考手册（std 40 包 + stdx 31 包完整中文 API 文档，共 420 章节）
  tools/                      【手册 3】cjcj 工具指南（cjpm、build.cj、cjcj-libs、cjdb (LLDB 23)、cjfmt、cjlint、cjcov、cjprof、HLE、LSPServer 等）
LICENSE                       CC BY 4.0 许可协议（源自上游仓颉文档）
NOTICE.md                     上游署名与衍生说明
```

## 参与修订

修订 API 示例时，请对照独立仓库 [cjcj-std](https://github.com/cjcj-dev/cjcj-std/tree/master/libs/std)（根目录下的 `libs/std/`）和 [cjcj-stdx](https://github.com/cjcj-dev/cjcj-stdx/tree/master/src/stdx)（`src/stdx/`）。两仓的开发分支均为 `master`。构建文档站本身不需要检出这些仓库。

运行时与后端分别见 [cjcj-runtime](https://github.com/cjcj-dev/cjcj-runtime) 和 [cjcj-llvm](https://github.com/cjcj-dev/cjcj-llvm)；工具及构建脚本库见 [cjcj-tools](https://github.com/cjcj-dev/cjcj-tools) 和 [cjcj-libs](https://github.com/cjcj-dev/cjcj-libs)。引用 [cjcj-formal](https://github.com/cjcj-dev/cjcj-formal) 的验证结果时，请同时注明验证所用的固定版本。

## 发布

推送到 `master` 时，GitHub Actions 会构建三册手册和门户，检查本地链接和锚点。检查通过后，将同一目录上传至 EdgeOne Makers，并校验[线上站点](https://cjcj.zxilly.com/)的提交版本和页面内容。手动运行工作流时也需选择 `master`。

仓库的 Actions 变量 `EDGEONE_PROJECT_ID` 指定生产项目，密钥 `EDGEONE_API_TOKEN` 使用该项目所属租户的 Makers 子令牌。

## 本地构建与预览

构建需要 Bash、GNU coreutils 和 [mdBook](https://github.com/rust-lang/mdBook/releases)（推荐 `v0.5.4`）。在仓库根目录执行：

```bash
export SITE_DIR="$(pwd -P)-site"
bash scripts/build-all.sh && python3 scripts/check-links.py "$SITE_DIR" && python3 -m http.server -d "$SITE_DIR" 8000
```

`SITE_DIR` 必须位于仓库外。请使用新目录、空目录或本脚本生成的站点目录。重新构建会替换整个站点，请勿在其中存放其他文件。

如需单独热重载预览某一册手册，也可直接运行：

```bash
mdbook serve books/guide --open
mdbook serve books/api --open
mdbook serve books/tools --open
```

## 许可与声明

- `books/guide/` 与 `books/tools/` 中源自上游 [cangjielanguage/cangjie_docs](https://github.com/cangjielanguage/cangjie_docs) 仓库的章节，以及 `books/api/` 中源自上游仓颉标准库文档（`cangjie_runtime/stdlib/doc`）与扩展库文档（`cangjie_stdx/doc`）的 API 手册，均遵循 **Creative Commons Attribution 4.0 International (CC BY 4.0)** 协议发布，版权归华为技术有限公司所有（详见 [LICENSE](LICENSE)、[COPYRIGHT](COPYRIGHT) 与 [NOTICE.md](NOTICE.md)）。
- 融合进统一章节体系的 `cjcj` 简介、`cjv` 与归档安装、Local Mode、分代并发 ZGC、LLVM 23 后端优化、交叉编译、WebAssembly (Wasm32)、API 多平台说明与版本变更日志由 `cjcj-dev` 针对 `cjcj` 自举工具链编写与维护，其中 Local Mode 章节同时参考了上游 `feature/modal-type` 分支的模态类型规范。
- `cjcj` 编译器与运行时代码本身遵循 **Apache-2.0 with Runtime Library Exception** 开源协议，详见 [cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)。
