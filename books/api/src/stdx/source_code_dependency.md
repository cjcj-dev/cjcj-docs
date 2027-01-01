# 扩展库源码集成指南

## 三种集成方式

stdx 有三种源码集成方式：git 源码依赖、本地源码依赖和仓颉中心仓源码依赖。

### git 源码依赖

在工程的 `cjpm.toml` 文件中，新增如下源码依赖配置：

```toml
[dependencies]
  stdx = { git = "https://github.com/cjcj-dev/cjcj-stdx.git", branch = "master", output-type = "dynamic" }
```

在工程的 cjpm.toml 文件所在目录，执行 `cjpm update` 命令即可同步更新本仓源码。

### 本地源码依赖

检出 [cjcj-stdx](https://github.com/cjcj-dev/cjcj-stdx) 的 `master` 分支后，在工程的 `cjpm.toml` 中指定包含 `cjpm.toml` 和 `build.cj` 的仓库根目录，不要指向 `src/stdx/`。

```toml
[dependencies]
  stdx = { path = "/path/to/cjcj-stdx", output-type = "dynamic" }
```

完成本地模块依赖添加之后，即可在项目中使用 stdx。

### 仓颉中心仓源码依赖

如果开发者不希望直接依赖本地源码，也可以通过仓颉中心仓依赖 stdx。

通过仓颉中心仓依赖 stdx 时，需要在工程中添加仓颉中心仓配置文件，并且在 cjpm.toml 文件中添加仓颉中心仓模块依赖。具体请参考[仓颉中心仓使用说明](https://pkgdocs.cangjie-lang.cn/docs/zh/1.0.0/central-repo/source_zh_cn/overview.html)

```toml
[dependencies]
  stdx = { version = "x.y.z", output-type="dynamic"}
```

完成仓颉中心仓模块依赖添加之后，即可在项目中使用 stdx。

## 包范围

目前源码依赖集成的 stdx 不包含 aspect_cj 和 syntax，并且在 Windows 平台上没有 fuzz 包。

## 支持平台

- Linux
- macOs
- Windows
- 交叉编译 OpenHarmony

## 交叉编译 OpenHarmony

Linux 和 macOS 平台交叉编译 OpenHarmony 需要配置交叉编译工具链的环境变量（非 DevEco Studio 项目），请参考[交叉编译指南](../../guide/compile_and_build/cross_compilation.html)。

1. OHOS_TOOLCHAIN_PATH (编译工具链中 Clang/LLVM 编译器的二进制目录, 如 /opt/buildtools/ohos_root/prebuilts/clang/ohos/linux-x86_64/llvm/bin)

2. OHOS_SYSROOT_PATH (OpenHarmony 系统头文件目录，如 /opt/buildtools/ohos_root/out/sdk/obj/third_party/musl/sysroot)

DevEco Studio 自带 OpenHarmony 交叉编译工具链，无需设置上面的环境变量。

交叉编译命令：cjpm build --target aarch64-linux-ohos 或者 cjpm build --target x86_64-linux-ohos

> **注意**：
>
> 部分版本 DevEco Studio 可能缺少 openssl 头文件， 构建过程中报错找不到 openssl 头文件，需要准备 openssl 头文件放入 DevEco Studio 的 sysroot 下。
>
> - Windows 常见路径如 `C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\native\sysroot\usr\include\openssl`。
>
> - macOS 常见路径如  `/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/native/sysroot/usr/include/openssl`。

## 依赖

从源码构建 `cjcj-stdx` 时，使用包含 FlatBuffers 工具和 CHIR 定义的匹配 SDK。在 Linux x86_64 上安装 Clang 和 OpenSSL 3 开发包后，可在仓库根目录执行 `cjpm build`。部分包还需编译原生互操作代码，由 `build.cj` 按目标平台选择。其他平台及工具链配置见[仓库构建说明](https://github.com/cjcj-dev/cjcj-stdx/blob/master/README_zh.md)。

## 注意事项

- 如果配置的 stdx 编译产物类型为 dynamic，且用户 cjpm 项目的产物为可执行文件，在手动运行可执行文件前，需要将工程目录下的 target/release/stdx 目录添加到 LD_LIBRARY_PATH（Linux）、DYLD_LIBRARY_PATH（macOS）、PATH（Windows） 环境变量中。
- 如果配置的 stdx 编译产物类型为 static，且用户使用了有 FFI 调用的库，则需要在项目的 cjpm.toml 文件的 `compile-option` 中手动添加链接选项。其对应关系如下表：

|  库名  | 链接选项 |
|  ----  | ----  |
| stdx.compress.tar  | -lstdx.compress.tarFFI |
| stdx.compress.zlib  | -lstdx.compress.zlibFFI |
| stdx.crypto.keys  | -lstdx.crypto.keysFFI -lcangjie-dynamicLoader-opensslFFI |
| stdx.crypto.x509  | -lstdx.crypto.x509FFI -lcangjie-dynamicLoader-opensslFFI |
| stdx.net.tls  | -lstdx.net.tlsFFI -lcangjie-dynamicLoader-opensslFFI |
| stdx.encoding.json  | -lstdx.encoding.jsonFFI |
| stdx.encoding.json.stream  | -lstdx.encoding.json.streamFFI |
| stdx.fuzz  | -lstdx.fuzzFFI |

## 常见问题

- 找不到 OpenSSL：检查 OpenSSL 3 开发包，或通过 `OPENSSL_INCLUDE_DIR` 指定头文件目录、`OPENSSL_ROOT_DIR` 指定安装根目录。
- 无法获取 zlib：可用 `STDX_ZLIB_SOURCE_DIR` 指定本地源码目录。未指定时，构建脚本先检查 `third_party/zlib`，再尝试用 Git 获取固定版本。
- 编译时出现 undefined reference to `CJ_XXX`：改为依赖 stdx 动态库，或在项目的 cjpm.toml 文件的 `compile-option` 中手动添加 `-lstdx.encoding.jsonFFI -lstdx.encoding.json.streamFFI -lstdx.compress.zlibFFI -lstdx.compress.tarFFI -lstdx.crypto.keysFFI -lstdx.crypto.x509FFI -lstdx.net.tlsFFI -lcangjie-dynamicLoader-opensslFFI`。
