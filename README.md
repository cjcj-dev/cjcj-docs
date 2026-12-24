# cjcj 仓颉文档 (`cjcj-docs`)

本仓库是 **[cjcj](https://github.com/cjcj-dev/cjcj)** 项目的中文文档站点源码，基于 [mdBook](https://rust-lang.github.io/mdBook/) 构建，整合了 **cjcj 专属指南与增强特性文档** 以及上游 **[cangjie_docs](https://github.com/cangjielanguage/cangjie_docs)** 的完整仓颉语言开发指南与工具链使用手册。

## 目录结构

```text
book.toml                     mdBook 站点配置
theme/custom.css              中文排版、表格与提示框样式
.github/workflows/deploy.yml  GitHub Pages 自动构建与部署工作流
src/
  SUMMARY.md                  全站导航目录
  cjcj/                       第一部分：cjcj 指南与独家增强（安装、Local Mode、ZGC、LLVM 23、Wasm32、交叉编译、变更日志）
  dev-guide/                  第二部分：仓颉编程语言开发指南（源自上游 cangjie_docs）
  tools/                      第三部分：工具链使用指南（源自上游 cangjie_docs，含 cjcj 差异说明）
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

- 本站点 `src/dev-guide/` 与 `src/tools/` 目录的内容基于官方 [cangjielanguage/cangjie_docs](https://github.com/cangjielanguage/cangjie_docs) 仓库（`dev` 分支），遵循 **Creative Commons Attribution 4.0 International (CC BY 4.0)** 协议发布，版权归华为技术有限公司所有（详见 [LICENSE](LICENSE)、[COPYRIGHT](COPYRIGHT) 与 [NOTICE.md](NOTICE.md)）。
- `src/cjcj/` 目录为 `cjcj-dev` 针对 `cjcj` 自举工具链编写的原创与增强文档，其中 Local Mode 章节同时参考了上游 `feature/modal-type` 分支的模态类型规范。
- `cjcj` 编译器与运行时代码本身遵循 **Apache-2.0 with Runtime Library Exception** 开源协议，详见 [cjcj-dev/cjcj](https://github.com/cjcj-dev/cjcj)。
