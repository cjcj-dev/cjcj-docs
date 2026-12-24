# 仓颉 (cjcj) API 参考手册

本手册为 **[cjcj](https://github.com/cjcj-dev/cjcj)** 仓颉编程语言**标准库（`std`）**与**扩展库（`stdx`）**的完整中文 API 参考，涵盖各包概述、函数、接口、类、枚举、结构体、宏、异常类型与可运行代码示例。

> **配套手册导航**
>
> - **[开发指南](../guide/)**：从「初识仓颉语言」到核心语法、泛型、并发、宏与 FFI，融合 `cjcj` 安装配置、Local Mode、分代并发 ZGC、LLVM 23 优化、交叉编译与 WebAssembly（Wasm32）开发。
> - **[工具指南](../tools/)**：`cjpm`、`cjdb`（LLDB 23）、`cjfmt`、`cjlint`、`cjcov`、`cjprof`、`HLE`、`LSPServer` 等完整命令行工具链手册。

---

## 文档结构与查阅方式

本手册分为两大部分，可通过左侧目录树或顶部全文检索（快捷键 `S`）快速定位目标包与符号：

| 部分 | 模块 | 内容范围 | 入口页面 |
| --- | --- | --- | --- |
| **第一部分** | **标准库（`std`）** | 随 SDK 默认内置的通用基础库，共 **40 个标准包**（核心类型、集合、并发、IO/文件系统、网络、时间、正则、反射、运行时、单元测试等） | [仓颉编程语言标准库概述](std/std_module_overview.md) |
| **第二部分** | **扩展库（`stdx`）** | 面向领域场景的官方扩展库，共 **31 个扩展包**（压缩归档、密码学与 X.509 证书、JSON/URL/Base64/Hex 编解码、HTTP/TLS、日志、Actor、Effect、序列化、语法解析、Fuzz、CHIR 与插件等） | [仓颉编程语言扩展库概述](stdx/libs_overview.md) · [扩展库源码集成指南](stdx/source_code_dependency.md) |

每个功能包均按统一结构组织：

- **包概述**：包的功能定位、平台说明与全量 API 索引表；
- **API 详情**：按常量与变量、类型别名、函数、内置类型、接口、类、枚举、结构体、宏、异常类分类详述签名、参数、返回值与异常行为；
- **示例教程**：覆盖常见使用场景的端到端仓颉代码示例。

### 常用标准库快速入口

- 核心与基础：[std.core](std/core/core_package_overview.md) · [std.collection](std/collection/collection_package_overview.md) · [std.collection.concurrent](std/collection_concurrent/collection_concurrent_package_overview.md) · [std.convert](std/convert/convert_package_overview.md) · [std.sort](std/sort/sort_package_overview.md)
- 系统、IO 与网络：[std.io](std/io/io_package_overview.md) · [std.fs](std/fs/fs_package_overview.md) · [std.env](std/env/env_package_overview.md) · [std.net](std/net/net_package_overview.md) · [std.process](std/process/process_package_overview.md) · [std.time](std/time/time_package_overview.md)
- 并发、内存与运行时：[std.concurrent](std/concurrent/concurrent_package_overview.md) · [std.sync](std/sync/sync_package_overview.md) · [std.ref](std/ref/ref_package_overview.md) · [std.runtime](std/runtime/runtime_package_overview.md) · [std.objectpool](std/objectpool/objectpool_package_overview.md)
- 元编程与测试：[std.ast](std/ast/ast_package_overview.md) · [std.deriving](std/deriving/deriving_package_overview.md) · [std.reflect](std/reflect/reflect_package_overview.md) · [std.regex](std/regex/regex_package_overview.md) · [std.unittest](std/unittest/unittest_package_overview.md)

### 常用扩展库快速入口

- 编解码与序列化：[stdx.encoding.json](stdx/encoding/json/json_package_overview.md) · [stdx.encoding.json.stream](stdx/encoding/json_stream/json_stream_package_overview.md) · [stdx.encoding.url](stdx/encoding/url/url_package_overview.md) · [stdx.encoding.base64](stdx/encoding/base64/base64_package_overview.md) · [stdx.encoding.hex](stdx/encoding/hex/hex_package_overview.md) · [stdx.serialization.serialization](stdx/serialization/serialization_package_overview.md)
- 网络、日志与压缩：[stdx.net.http](stdx/net/http/http_package_overview.md) · [stdx.net.tls](stdx/net/tls/tls_package_overview.md) · [stdx.log](stdx/log/log_package_overview.md) · [stdx.logger](stdx/logger/logger_package_overview.md) · [stdx.compress.zlib](stdx/compress/zlib/zlib_package_overview.md) · [stdx.compress.tar](stdx/compress/tar/tar_package_overview.md)
- 安全与密码学：[stdx.crypto.digest](stdx/crypto/digest/crypto_digest_package_overview.md) · [stdx.crypto.crypto](stdx/crypto/crypto/crypto_package_overview.md) · [stdx.crypto.keys](stdx/crypto/keys/keys_package_overview.md) · [stdx.crypto.x509](stdx/crypto/x509/x509_package_overview.md)

---

## `cjcj v0.0.6` API 增强与多平台支持亮点

在原生目标（Linux / macOS / Windows）完整提供全部标准库与扩展库能力的基础上，`cjcj v0.0.6` 新增并完善了以下关键 API 与目标平台支持：

### 1. 原生目标 `local_mode_api` 支持（`@local` / `@local!` / `@local?`）

原生目标支持面向栈/区域局部生命周期的 `local_mode_api` 模态类型注解（`@local`、`@local!`、`@local?`），在 [`std.core`](std/core/core_package_overview.md)、[`std.collection`](std/collection/collection_package_overview.md)、[`std.io`](std/io/io_package_overview.md)、[`std.fs`](std/fs/fs_package_overview.md) 与 [`std.ast`](std/ast/ast_package_overview.md) 等核心包中提供对应的模态重载与局部接口，帮助热路径减少堆逃逸与 GC 压力。语言规则详见 [开发指南 · 局部内存管理（Local Mode）](../guide/local_mode/local_mode.html)。

### 2. WebAssembly（`wasm32-wasi` 与 `wasm32-js`）库覆盖范围

`cjcj v0.0.6` 为 WebAssembly 两个子目标提供高覆盖度的标准库与扩展库预编译包，并已随全部 **3 套 `*-wasm` SDK** 以及独立的 **`cjcj-stdx-0.0.6-wasm.zip`** 归档一同发布：

| 目标平台 | 标准库（`std.*`） | 扩展库（`stdx.*`） | 重点覆盖能力 |
| --- | --- | --- | --- |
| **`wasm32-wasi`** | **36 个包** | **23 个包** | 完整支持 [`std.ref`](std/ref/ref_package_overview.md)（基于 ZGC 的 `WeakRef`）、[`std.runtime`](std/runtime/runtime_package_overview.md)、[`std.regex`](std/regex/regex_package_overview.md)、[`std.unittest`](std/unittest/unittest_package_overview.md)；以及纯 C99 实现的 [`stdx.crypto.digest`](stdx/crypto/digest/crypto_digest_package_overview.md) 与 [`stdx.crypto.crypto`](stdx/crypto/crypto/crypto_package_overview.md)、[`stdx.compress.zlib`](stdx/compress/zlib/zlib_package_overview.md) / [`stdx.compress.tar`](stdx/compress/tar/tar_package_overview.md) 等 |
| **`wasm32-js`** | **34 个包** | **20 个包** | 面向浏览器与 JS 宿主环境的精简核心子集，开箱即用于全部 3 套 `*-wasm` SDK 及 `cjcj-stdx-0.0.6-wasm.zip` |

> **提示**：各 API 在特定操作系统或目标平台上如存在限制，具体行为以对应包与函数文档中的「注意 / 平台说明」为准。WebAssembly 编译、链接与宿主集成指南请参阅 [开发指南 · WebAssembly (Wasm32) 开发指南](../guide/compile_and_build/wasm32.html)。
