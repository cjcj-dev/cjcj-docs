# 全平台交叉编译指南

`cjcj` 以「按需下载整合包 + 零额外配置基础件」为目标，在每次发布中直接提供面向 **Windows、Android、OpenHarmony（OHOS）、iOS、Linux 与 WebAssembly（Wasm32）** 的交叉编译整合 SDK。整合包内已预置对应目标平台的标准库、运行时库、头文件与链接器辅助组件。

---

## 交叉编译包总览（v0.0.5）

| 宿主平台 | 推荐下载归档 | 支持交叉目标 | 对应目标 Triple |
|---|---|---|---|
| **Linux x64** | `cjcj-0.0.5-linux-x64.tar.gz` | Windows x64（内置） | `x86_64-w64-mingw32` |
| **Linux x64** | `cjcj-0.0.5-linux-x64-android.tar.gz` | Android ARM64 | `aarch64-linux-android` |
| **Linux x64** | `cjcj-0.0.5-linux-x64-ohos.tar.gz` | OHOS ARM64 / x64、Windows x64 | `aarch64-linux-ohos`、`x86_64-linux-ohos`、`x86_64-w64-mingw32` |
| **Linux x64** | `cjcj-0.0.5-linux-x64-wasm.tar.gz` | WebAssembly (WASI) | `wasm32-wasi` |
| **Linux aarch64** | `cjcj-0.0.5-linux-aarch64.tar.gz` | Windows x64（内置） | `x86_64-w64-mingw32` |
| **macOS Apple Silicon** | `cjcj-0.0.5-darwin-arm64-ios.tar.gz` | iOS 真机与模拟器 | `aarch64-apple-ios`、`aarch64-apple-ios-simulator`、`x86_64-apple-ios-simulator` |
| **macOS Apple Silicon** | `cjcj-0.0.5-darwin-arm64-android.tar.gz` | Android ARM64 | `aarch64-linux-android` |
| **macOS Apple Silicon** | `cjcj-0.0.5-darwin-arm64-ohos.tar.gz` | OHOS ARM64 | `aarch64-linux-ohos` |
| **macOS Apple Silicon** | `cjcj-0.0.5-darwin-arm64-wasm.tar.gz` | WebAssembly (WASI) | `wasm32-wasi` |
| **Windows x64** | `cjcj-0.0.5-windows-x64-android.zip` | Android ARM64、Linux x64 | `aarch64-linux-android`、`x86_64-unknown-linux-gnu` |
| **Windows x64** | `cjcj-0.0.5-windows-x64-ohos.zip` | OHOS ARM64 / x64 | `aarch64-linux-ohos`、`x86_64-linux-ohos` |
| **Windows x64** | `cjcj-0.0.5-windows-x64-wasm.zip` | WebAssembly (WASI) | `wasm32-wasi` |

> **说明**：每个交叉编译整合包本身都是完整的宿主 SDK，解压并 `source envsetup.sh`（或 `. .\envsetup.ps1`）后即可同时进行本机编译与交叉编译，无需再单独下载基础宿主 SDK。

---

## 各目标交叉编译实践

### 1. Linux → Windows x64

Linux x64 与 Linux aarch64 的**基础 SDK** 已直接包含 Windows x64 交叉编译运行时与标准库。配合 `llvm-mingw` sysroot（`v0.0.5` 发布链使用 `llvm-mingw` MSVCRT 工具链）即可生成原生 Windows `.exe`：

```bash
cjc --target=x86_64-w64-mingw32 \
    -B /path/to/llvm-mingw/bin \
    --sysroot=/path/to/llvm-mingw/x86_64-w64-mingw32 \
    -O2 main.cj -o app.exe
```

将产物与 `$CANGJIE_HOME/runtime/lib/windows_x86_64_cjnative/` 下所需的运行时 DLL（或选择 `--static-std` 静态链接标准库）一并拷贝至 Windows 即可运行。

### 2. Android（ARM64）

1. 下载并激活对应宿主平台的 `-android` 整合包。
2. 准备 **Android NDK**（`v0.0.5` 推荐与验证版本为 NDK `27.3.13750724` / r27c），定位其预编译工具链目录：

```bash
export NDK_TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
# macOS 上目录为 darwin-x86_64，Windows 上为 windows-x86_64
```

3. 使用 `cjc` 编译 Android ARM64 可执行程序或动态库（API 级别可按目标设备选择，如 `31`）：

```bash
cjc --target=aarch64-linux-android31 \
    -B "$NDK_TOOLCHAIN/bin" \
    --sysroot="$NDK_TOOLCHAIN/sysroot" \
    -O2 main.cj -o app_android
```

如需构建供 Android App（JNI / Java 互操作）加载的 `.so` 动态库，增加 `--output-type=dylib`；详见 [仓颉-Java 互操作](../dev-guide/multiplatform/cangjie-android-Java.md)。

### 3. OpenHarmony（OHOS ARM64 / x86_64）

1. 下载并激活对应宿主平台的 `-ohos` 整合包。
2. 准备 **OpenHarmony Native SDK**（`v0.0.5` 验证基线为 `5.0.1-Release`），设定 `OHOS_NATIVE` 指向其 `native` 目录：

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

1. 下载并激活 `cjcj-0.0.5-darwin-arm64-ios.tar.gz`，确保本机已安装 Xcode。
2. 使用 `xcrun --show-sdk-path` 自动获取对应 iOS / Simulator SDK 路径：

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

关于 iOS 框架封装与 Objective-C 互操作，可进一步阅读 [仓颉-ObjC 互操作](../dev-guide/multiplatform/cangjie-ios-objc.md)。

### 5. WebAssembly (`wasm32-wasi`)

`-wasm` 整合包已完整内置 `wasm-ld` 与 `wasi-sysroot` 21.0，无需安装任何第三方 sysroot，一条命令即可完成交叉编译：

```bash
cjc --target=wasm32-wasi -O2 main.cj -o main.wasm
node "$CANGJIE_HOME/tools/wasm/run_wasi.mjs" main.wasm
```

更多细节见 [WebAssembly (Wasm32) 开发指南](./wasm32.md)。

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

可使用 `@When` 根据目标操作系统与架构编写条件代码：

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

更多通用交叉编译选项与系统库配置可参阅第二部分的 [交叉编译](../dev-guide/compile_and_build/cross_compilation.md)。
