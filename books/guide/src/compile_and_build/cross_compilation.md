# 交叉编译

开发者编写的仓颉程序可通过交叉编译部署到不同体系架构与操作系统平台上。`cjcj` 以「按需下载整合包 + 零额外配置基础件」为目标，在每次发布中直接提供面向 **Windows、Android、OpenHarmony（OHOS）、iOS、Linux 与 WebAssembly（Wasm32）** 的交叉编译整合 SDK，内置对应目标平台的标准库、运行时库、头文件与链接器辅助组件。

---

## 交叉编译整合包总览（`v0.0.8`）

> **推荐通过 `cjv` 安装交叉编译目标**：使用版本管理器 [`cjv`](https://github.com/Zxilly/cjv) 可直接按目标添加交叉编译支持，例如 `cjv install cjcj -t wasm`（同时支持 `android`、`ohos`、`ios`），详见 [安装与环境配置](../first_understanding/install.md)。如需手动下载整合包，可参考下表：

| 宿主平台 | 推荐下载归档 | 支持交叉目标 | 对应目标 Triple |
|---|---|---|---|
| **Linux x64** | `cjcj-0.0.8-linux-x64.tar.gz` | Windows x64（内置） | `x86_64-w64-mingw32` |
| **Linux x64** | `cjcj-0.0.8-linux-x64-android.tar.gz` | Android ARM64 | `aarch64-linux-android` |
| **Linux x64** | `cjcj-0.0.8-linux-x64-ohos.tar.gz` | OHOS ARM64 / x64、Windows x64 | `aarch64-linux-ohos`、`x86_64-linux-ohos`、`x86_64-w64-mingw32` |
| **Linux x64** | `cjcj-0.0.8-linux-x64-wasm.tar.gz` | WebAssembly (WASI / JS) | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） |
| **Linux aarch64** | `cjcj-0.0.8-linux-aarch64.tar.gz` | Windows x64（内置） | `x86_64-w64-mingw32` |
| **macOS Apple Silicon** | `cjcj-0.0.8-darwin-arm64-ios.tar.gz` | iOS 真机与模拟器 | `aarch64-apple-ios`、`aarch64-apple-ios-simulator`、`x86_64-apple-ios-simulator` |
| **macOS Apple Silicon** | `cjcj-0.0.8-darwin-arm64-android.tar.gz` | Android ARM64 | `aarch64-linux-android` |
| **macOS Apple Silicon** | `cjcj-0.0.8-darwin-arm64-ohos.tar.gz` | OHOS ARM64 | `aarch64-linux-ohos` |
| **macOS Apple Silicon** | `cjcj-0.0.8-darwin-arm64-wasm.tar.gz` | WebAssembly (WASI / JS) | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） |
| **Windows x64** | `cjcj-0.0.8-windows-x64-android.zip` | Android ARM64、Linux x64 | `aarch64-linux-android`、`x86_64-unknown-linux-gnu` |
| **Windows x64** | `cjcj-0.0.8-windows-x64-ohos.zip` | OHOS ARM64 / x64 | `aarch64-linux-ohos`、`x86_64-linux-ohos` |
| **Windows x64** | `cjcj-0.0.8-windows-x64-wasm.zip` | WebAssembly (WASI / JS) | `wasm32-wasi`、`wasm32-js`（可叠加 `wasm32-wasip2` / `wasm32-wasip3`） |

> **说明**：每个交叉编译整合包本身都是完整的宿主 SDK，解压并 `source envsetup.sh`（或 `. .\envsetup.ps1`）后即可同时进行本机编译与交叉编译，无需再单独下载基础宿主 SDK。

---

## 支持的编译目标与目标三元组名称

目标三元组名称由架构、供应商（无歧义时可省略）与系统组成，通过 `cjc --target=<triple>` 指定（需使用包含对应目标库的 SDK）：

| 编译目标名称 | 其他别名 | 编译目标说明 | 补充说明 |
|---|---|---|---|
| `x86_64-unknown-linux-gnu` | `x86_64-linux-gnu` | x86_64 架构 Linux 平台 | — |
| `aarch64-unknown-linux-gnu` | `aarch64-linux-gnu`, `arm64-unknown-linux-gnu`, `arm64-linux-gnu` | aarch64 架构 Linux 平台 | — |
| `x86_64-w64-mingw32` | `x86_64-windows-gnu`, `x86_64-pc-windows-gnu`, `x86_64-unknown-windows-gnu`, `x86_64-pc-w64-mingw32` | x86_64 架构 Windows 平台 | — |
| `aarch64-linux-android<integer>` | `aarch64-unknown-linux-android<integer>`, `arm64-unknown-linux-android<integer>`, `arm64-linux-android<integer>` | aarch64 架构 Android 平台 | `<integer>` 为 Android API Level（省略时默认 26）；不同数字互不等价。 |
| `x86_64-linux-ohos` | `x86_64-unknown-linux-ohos` | x86_64 架构 OpenHarmony 平台 | — |
| `aarch64-linux-ohos` | `aarch64-unknown-linux-ohos`, `arm64-unknown-linux-ohos`, `arm64-linux-ohos` | aarch64 架构 OpenHarmony 平台 | — |
| `aarch64-apple-darwin` | `arm64-apple-darwin` | Apple Silicon macOS 平台 | — |
| `x86_64-apple-darwin` | — | Intel macOS 平台 | — |
| `aarch64-apple-ios<number>` | `arm64-apple-ios<number>` | aarch64 架构 iOS 真机平台 | `<number>` 为 iOS 版本号（如 `17.5` / `18`）；不同数字互不等价。 |
| `aarch64-apple-ios<number>-simulator` | `arm64-apple-ios<number>-simulator` | aarch64 架构 iOS 模拟器平台 | 同上 |
| `x86_64-apple-ios<number>-simulator` | — | x86_64 架构 iOS 模拟器平台 | 同上 |
| `wasm32-wasi` | `wasm32-wasip1`, `wasm32-unknown-wasi`, `wasm32-unknown-wasip1` | WebAssembly WASI Preview 1 目标（36 个 `std.*` 包） | 详见 [WebAssembly (Wasm32) 开发指南](./wasm32.md) |
| `wasm32-wasip2` | `wasm32-unknown-wasip2` | WebAssembly WASI 0.2 / Component Model 目标（37 个 `std.*` 包，含 `std.net`） | 支持 `--wasm-wit`、`--wasm-world`、`--wasm-adapter` 及 `stdx.net.http` |
| `wasm32-wasip3` | `wasm32-unknown-wasip3` | WebAssembly WASI 0.3 / Component Model Async 目标（37 个 `std.*` 包，直连 `wasi:sockets@0.3.0`） | 默认开启 `--wasm-async`，支持 `--wasm-wit` / `--wasm-world` / `--wasm-adapter` 及基于 `wasi:http@0.3.0` 的 `stdx.net.http` |
| `wasm32-js` | `wasm32-unknown-js` | 浏览器 / JS 宿主 WebAssembly 目标（35 个 `std.*` 包，含无文件系统 `std.unittest`） | 随三个 `*-wasm` SDK 内置，支持 `@JS` / `@JSExport`、`--wasm-js-asset` 与浏览器端 `cjc-browser-sdk.mjs` |

---

## 各目标交叉编译与部署实践

### 1. Linux → Windows x64

Linux x64 与 Linux aarch64 的**基础 SDK** 已直接包含 Windows x64 交叉编译运行时与标准库。配合 `llvm-mingw` sysroot（`v0.0.8` 发布链使用 `llvm-mingw` MSVCRT 工具链）即可生成原生 Windows `.exe`：

```bash
cjc --target=x86_64-w64-mingw32 \
    -B /path/to/llvm-mingw/bin \
    --sysroot=/path/to/llvm-mingw/x86_64-w64-mingw32 \
    -O2 main.cj -o app.exe
```

将产物与 `$CANGJIE_HOME/runtime/lib/windows_x86_64_cjnative/` 下所需的运行时 DLL（或使用 `--static-std` 静态链接标准库）一并拷贝至 Windows 即可运行。

### 2. Android（ARM64）

#### 环境准备与编译

1. 下载并激活对应宿主平台的 `-android` 整合包（例如 `cjcj-0.0.8-linux-x64-android.tar.gz`）。
2. 准备 **Android NDK**（`v0.0.8` 推荐与验证版本为 NDK `27.3.13750724` / r27c），定位其预编译工具链目录：

```bash
export NDK_TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
# macOS 上目录为 darwin-x86_64，Windows 上为 windows-x86_64
```

3. 使用 `cjc` 编译 Android ARM64 可执行程序（API 级别可按目标设备选择，例如 `31`；若特定 NDK 布局需要显式查找 `libclang_rt.builtins-aarch64-android.a`，可补充 `-L "$NDK_TOOLCHAIN/lib/clang/<ver>/lib/linux"`）：

```bash
cjc --target=aarch64-linux-android31 \
    -B "$NDK_TOOLCHAIN/bin" \
    --sysroot="$NDK_TOOLCHAIN/sysroot" \
    -O2 main.cj -o app_android
```

如需构建供 Android App（JNI / Java 互操作）加载的 `.so` 动态库，增加 `--output-type=dylib`；详见 [仓颉-Java 互操作](../multiplatform/cangjie-android-Java.md)。

#### 通过 `adb` 部署和运行

编译完成后，将可执行程序及目标运行时库推送至设备运行（运行时目录名以实际 SDK 中的 `runtime/lib/linux_android*_aarch64_cjnative/` 为准）：

```bash
adb push ./app_android /data/local/tmp/
adb push "$CANGJIE_HOME/runtime/lib/linux_android31_aarch64_cjnative/"* /data/local/tmp/
adb shell "chmod +x /data/local/tmp/app_android"
adb shell "LD_LIBRARY_PATH=/data/local/tmp /data/local/tmp/app_android"
```

### 3. OpenHarmony（OHOS ARM64 / x86_64）

1. 下载并激活对应宿主平台的 `-ohos` 整合包。
2. 准备 **OpenHarmony Native SDK**（`v0.0.8` 验证基线为 `5.0.1-Release`），设定 `OHOS_NATIVE` 指向其 `native` 目录：

```bash
# 编译 OHOS ARM64
cjc --target=aarch64-linux-ohos \
    -B "$OHOS_NATIVE/llvm/bin" \
    --sysroot="$OHOS_NATIVE/sysroot" \
    -O2 main.cj -o app_ohos_arm64

# 编译 OHOS x86_64（Linux / Windows -ohos 整合包提供）
cjc --target=x86_64-linux-ohos \
    -B "$OHOS_NATIVE/llvm/bin" \
    --sysroot="$OHOS_NATIVE/sysroot" \
    -O2 main.cj -o app_ohos_x64
```

### 4. iOS 真机与模拟器（macOS Apple Silicon 宿主）

#### 编译静态库

1. 下载并激活 `cjcj-0.0.8-darwin-arm64-ios.tar.gz`，确保本机已安装 Xcode 及 iOS SDK 组件。
2. 使用 `xcrun --show-sdk-path` 获取 iOS / Simulator SDK 路径并产出静态库（当前 iOS 目标推荐产出静态库供 Xcode 工程链接）：

```bash
# iOS 真机（ARM64）
IOS_SDK=$(xcrun --sdk iphoneos --show-sdk-path)
cjc --target=aarch64-apple-ios \
    --sysroot="$IOS_SDK" \
    --output-type=staticlib \
    -O2 lib.cj -o libdemo_ios.a

# iOS 模拟器（Apple Silicon Mac）
SIM_SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
cjc --target=aarch64-apple-ios-simulator \
    --sysroot="$SIM_SDK" \
    --output-type=staticlib \
    -O2 lib.cj -o libdemo_sim_arm64.a

# iOS 模拟器（x86_64）
cjc --target=x86_64-apple-ios-simulator \
    --sysroot="$SIM_SDK" \
    --output-type=staticlib \
    -O2 lib.cj -o libdemo_sim_x64.a
```

#### Xcode 工程链接配置

除将编译生成的 `.a` 静态库加入 Xcode 工程外，还需完成以下链接配置：

1. 根据目标设备选择目录，并将其下所有 `.a` 文件添加到 Xcode 工程：
   - 真机：`$CANGJIE_HOME/lib/ios_aarch64_cjnative`
   - 模拟器：`$CANGJIE_HOME/lib/ios_simulator_aarch64_cjnative`（或 `ios_simulator_x86_64_cjnative`）
2. 在 `Build Settings > Other Linker Flags` 中**按顺序**添加（将 `$CANGJIE_HOME` 与目标子目录替换为实际路径）：
   - `$CANGJIE_HOME/lib/ios_aarch64_cjnative/section.o`
   - `$CANGJIE_HOME/lib/ios_aarch64_cjnative/cjstart.o`
   - `-lc++`
   - 若使用 Xcode 15 且遇到 compact unwind 偏移限制报错，可额外添加 `-Wl,-ld_classic` 或 `-Wl,-no_compact_unwind`。
3. 将 `Build Settings > Dead Code Stripping` 设为 `No`。

关于 iOS 框架封装与 Objective-C 互操作，可进一步阅读 [仓颉-ObjC 互操作](../multiplatform/cangjie-ios-objc.md)。

### 5. WebAssembly（`wasm32-wasi` / `wasm32-wasip2` / `wasm32-wasip3` / `wasm32-js`）

三个 `*-wasm` 整合包（`linux-x64-wasm`、`darwin-arm64-wasm`、`win32-x64-wasm`）均已完整内置 `wasm-ld`、`wasi-sysroot` 21.0、`wasm32-wasi`（36 个 `std.*` 包）与 `wasm32-js`（35 个 `std.*` 包），无需安装任何第三方 sysroot 即可交叉编译；叠加 WASI 0.2 / 0.3 工具链层后还可通过 `--target=wasm32-wasip2` 或 `--target=wasm32-wasip3` 直接编译携带 `std.net` / `stdx.net.http` 的 WASI 0.2 组件与 WASI 0.3 异步组件。配合独立扩展包 `cjcj-stdx-0.0.8-wasm.zip` 可使用 23 个（WASI P1）/ 25 个（WASI P2 / P3）/ 20 个（JS）`stdx.*` 包：

```bash
# 编译并运行 wasm32-wasi
cjc --target=wasm32-wasi -O2 main.cj -o main.wasm
node "$CANGJIE_HOME/tools/wasm/run_wasi.mjs" main.wasm

# 编译并运行 wasm32-js（自动生成流式加载 main_js.mjs）
cjc --target=wasm32-js -O2 main.cj -o main_js.wasm
node main_js.mjs

# 编译并运行 wasm32-wasip2（产出经校验的 WASI 0.2 组件）
cjc --target=wasm32-wasip2 -O2 main.cj -o main_p2.wasm
wasmtime run -W exceptions=y main_p2.wasm

# 编译并运行 wasm32-wasip3（产出经校验的 WASI 0.3 异步组件）
cjc --target=wasm32-wasip3 -O2 main.cj -o main_p3.wasm
wasmtime run -W exceptions=y -W component-model-async=y -S p3=y main_p3.wasm
```

更多编译选项、WIT 组件封装、独立 `cjcj-stdx-<version>-wasm.zip` 链接方式、多栈并发 JSPI 与 `CJ_WASM_GOGC` 调优见 [WebAssembly (Wasm32) 开发指南](./wasm32.md)。

---

## 在 `cjpm` 工程中配置交叉编译

对于多包工程，建议在 `cjpm.toml` 中按目标 Triple 声明交叉编译参数，然后通过 `cjpm build --target=<triple>` 构建：

```toml
[target.aarch64-linux-android31]
compile-option = "-B /path/to/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin --sysroot=/path/to/ndk/toolchains/llvm/prebuilt/linux-x86_64/sysroot"
link-option = ""

[target.wasm32-wasi]
compile-option = "-O2"
```

执行构建：

```bash
cjpm build --target=aarch64-linux-android31
cjpm build --target=wasm32-wasi
```

### 宏依赖的宿主/目标自动分离

当工程依赖了仓颉宏包（`macro package`）时，`cjpm` 与 `cjc` 会自动执行**宿主/目标分离编译**：
- 宏包本体在**宿主平台**编译并加载执行宏展开；
- 展开后的业务代码及其依赖库按 `--target` 交叉编译至目标平台（包括 Android、OHOS、iOS 与 Wasm32）。

### 条件编译隔离平台差异

可使用 `@When` 根据目标操作系统与架构编写条件代码（完整规则参见 [条件编译](./conditional_compilation.md)）：

```cangjie
@When[os == "Linux"]
func platformName(): String { "Linux" }

@When[os == "Windows"]
func platformName(): String { "Windows" }

@When[os == "macOS"]
func platformName(): String { "macOS" }

@When[os == "iOS"]
func platformName(): String { "iOS" }

@When[arch == "wasm32"]
func platformName(): String { "WebAssembly" }
```
