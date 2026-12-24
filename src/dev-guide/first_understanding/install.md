# 安装与环境配置

`cjcj` 提供编译器（`cjc`）、项目管理工具（`cjpm`）、调试器（`cjdb`）、格式化工具（`cjfmt`）、静态检查工具（`cjlint`）、覆盖率与性能分析工具（`cjcov` / `cjprof`）以及语言服务器（`LSPServer`）等完整仓颉开发工具链。SDK 以**可重定位压缩包**形式分发，无需 root 权限即可解压即用。

所有正式发布包均托管在 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest)，并附带同名 `.sha256` 校验文件。

> **版本提示**
>
> 下文命令以当前最新正式版 **`v0.0.6`** 为例；如需安装其他版本，将版本号替换为对应 Tag 即可。若需同时交叉编译 Android / OpenHarmony / iOS / WebAssembly，可直接下载对应的交叉编译整合包（参见 [交叉编译](../compile_and_build/cross_compilation.md)）。

---

## Linux（x64 / aarch64）

### 系统要求

- **架构与基线**：`x86_64` 或 `aarch64` Linux，建议 glibc `>= 2.27`、Linux Kernel `>= 4.15` 及 `libstdc++ >= 6.0.24`。
- **关于 `cjdb` 与外部依赖**：自 `v0.0.4` 起，`cjcj` 在 Linux / macOS / Windows 全平台随包内置了独立 Python 3.11 与正确配置 `$ORIGIN/../lib` RPATH 的 **LLDB 23** 调试器，不再要求宿主系统预先安装 `libpython3.11.so`；同时运行时已全面移除 `libboundscheck` 外部依赖。
- 若在较旧的 Linux 发行版上需要安装基础 C/C++ 开发包或使用依赖 OpenSSL 3 的 `stdx` TLS 能力，可参阅附录 [Linux 版本工具链的支持与安装](../Appendix/linux_toolchain_install.md)。

### 下载与配置

以 `linux-x64` 为例（ARM64 请将 `linux-x64` 替换为 `linux-aarch64`）：

```bash
# 1. 下载 SDK 归档与 SHA-256 校验文件
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-0.0.6-linux-x64.tar.gz
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-0.0.6-linux-x64.tar.gz.sha256

# 2. 校验完整性
sha256sum -c cjcj-0.0.6-linux-x64.tar.gz.sha256

# 3. 解压至目标目录（例如 $HOME/.local/cjcj）
mkdir -p "$HOME/.local/cjcj"
tar -xzf cjcj-0.0.6-linux-x64.tar.gz -C "$HOME/.local/cjcj"

# 4. 激活环境变量（支持 bash / zsh / sh）
source "$HOME/.local/cjcj/cangjie/envsetup.sh"
```

`envsetup.sh` 仅对当前 shell 会话生效。如需在每次打开终端时自动生效，可将最后一行追加到 `~/.bashrc` 或 `~/.zshrc`。

---

## macOS（Apple Silicon / Intel）

支持 macOS 12.0 及以上版本。以 Apple Silicon (`darwin-arm64`) 为例（Intel Mac 请替换为 `darwin-x64`）：

```bash
# 1. 下载与校验
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-0.0.6-darwin-arm64.tar.gz
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-0.0.6-darwin-arm64.tar.gz.sha256
shasum -a 256 -c cjcj-0.0.6-darwin-arm64.tar.gz.sha256

# 2. 解压
mkdir -p "$HOME/.local/cjcj"
tar -xzf cjcj-0.0.6-darwin-arm64.tar.gz -C "$HOME/.local/cjcj"

# 3. 若浏览器下载触发 Gatekeeper 隔离属性，可清除 quarantine 标记
xattr -dr com.apple.quarantine "$HOME/.local/cjcj/cangjie"

# 4. 激活环境
source "$HOME/.local/cjcj/cangjie/envsetup.sh"
```

macOS 上进行原生链接需要安装 Xcode Command Line Tools：

```bash
xcode-select --install
```

---

## Windows（x64）

1. 从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 下载 `cjcj-0.0.6-windows-x64.zip` 与 `cjcj-0.0.6-windows-x64.zip.sha256`。
2. 在 PowerShell 中校验哈希并解压：

```powershell
# 校验 SHA-256（与 .sha256 文件内容比对）
Get-FileHash .\cjcj-0.0.6-windows-x64.zip -Algorithm SHA256
Get-Content .\cjcj-0.0.6-windows-x64.zip.sha256

# 解压到例如 C:\cjcj
Expand-Archive -Path .\cjcj-0.0.6-windows-x64.zip -DestinationPath C:\cjcj
```

3. 根据所用命令行环境激活工具链：

```powershell
# PowerShell
. C:\cjcj\cangjie\envsetup.ps1
```

```cmd
:: Command Prompt (cmd.exe)
call C:\cjcj\cangjie\envsetup.bat
```

```bash
# Git Bash / MSYS2
source /c/cjcj/cangjie/envsetup.sh
```

> **提示**：Windows 版 `cjcj` 内置基于 `llvm-mingw` 的链接工具链与运行时库，无需额外安装 MSVC 或 MinGW 即可编译并运行仓颉程序。

### Windows 持久化环境变量（可选）

如果希望在每次新开 CMD / PowerShell 窗口时自动生效，可在「查看高级系统设置 → 环境变量」中配置用户变量：

1. 新建 `CANGJIE_HOME`，设为解压后的 `cangjie` 目录（例如 `C:\cjcj\cangjie`）。
2. 在 `Path` 中依次添加：
   - `%CANGJIE_HOME%\bin`
   - `%CANGJIE_HOME%\tools\bin`
   - `%CANGJIE_HOME%\tools\lib`
   - `%CANGJIE_HOME%\runtime\lib\windows_x86_64_cjnative`
   - `%USERPROFILE%\.cjpm\bin`（用于通过 `cjpm install` 安装的二进制）
3. 保存后重新打开终端窗口即可生效。

---

## `envsetup` 脚本做了什么

激活 `envsetup.sh` / `envsetup.ps1` / `envsetup.bat` 后，当前 shell 会自动配置以下环境变量：

| 变量 | 说明 |
|---|---|
| `CANGJIE_HOME` | 指向解压后的 SDK 根目录（如 `.../cangjie`） |
| `PATH` | 将 `$CANGJIE_HOME/bin` 与 `$CANGJIE_HOME/tools/bin` 加入搜索路径 |
| `LD_LIBRARY_PATH`（Linux） / `DYLD_FALLBACK_LIBRARY_PATH`（macOS） | 指向 `$CANGJIE_HOME/runtime/lib/<platform>_cjnative` 与 `$CANGJIE_HOME/tools/lib` |

`envsetup` 仅依赖当前脚本所在路径自动推导 `CANGJIE_HOME`，因此整个 SDK 目录可自由移动，移动后重新 `source` 即可。

---

## 配置独立 `stdx` 扩展库

`stdx` 提供 HTTP、TLS、JSON、加密算法、编码、模糊测试等扩展能力，随每个版本作为独立压缩包发布（原生宿主平台为 `cjcj-stdx-0.0.6-<platform>.zip`，WebAssembly 目标另提供平台无关的 `cjcj-stdx-0.0.6-wasm.zip`）。

### 1. 下载并解压 `stdx`

```bash
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-stdx-0.0.6-linux-x64.zip
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-stdx-0.0.6-linux-x64.zip.sha256
sha256sum -c cjcj-stdx-0.0.6-linux-x64.zip.sha256

unzip cjcj-stdx-0.0.6-linux-x64.zip -d "$HOME/.local/cjcj-stdx"
```

解压后目录结构一般为 `<stdx_root>/<platform>_cjnative/{dynamic,static}/stdx`。

### 2. 在 `cjpm.toml` 中引用 `stdx`

在工程的 `cjpm.toml` 中通过 `[target.<triple>.bin-dependencies]` 指定 `stdx` 目录（以 Linux x64 动态链接为例）：

```toml
[target.x86_64-unknown-linux-gnu.bin-dependencies]
path-option = ["/path/to/cjcj-stdx/linux_x86_64_cjnative/dynamic/stdx"]
```

各宿主平台对应的 target 节名与路径前缀：

| 平台 | `cjpm.toml` target 键 | 目录前缀 |
|---|---|---|
| Linux x64 | `x86_64-unknown-linux-gnu` | `linux_x86_64_cjnative` |
| Linux aarch64 | `aarch64-unknown-linux-gnu` | `linux_aarch64_cjnative` |
| macOS Apple Silicon | `aarch64-apple-darwin` | `darwin_aarch64_cjnative` |
| macOS Intel | `x86_64-apple-darwin` | `darwin_x86_64_cjnative` |
| Windows x64 | `x86_64-w64-mingw32` | `windows_x86_64_cjnative` |
| WebAssembly (WASI) | `wasm32-wasi` | `wasm32_wasi_cjnative`（`static/stdx`，详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)） |
| WebAssembly (JS) | `wasm32-js` | `wasm32_js_cjnative`（`static/stdx`，详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)） |

也可通过环境变量 `CANGJIE_STDX_PATH` 配合构建脚本或 `cjc --import-path` / `-L` 手动指定。

---

## 校验安装

执行以下命令确认编译器、包管理器与调试器均已就绪：

```bash
cjc -v
cjpm -v
cjdb --version
```

编写并运行一个最小程序验证完整编译与运行链路（更多示例见下一节 [运行第一个仓颉程序](./hello_world.md)）：

```bash
cat <<'EOF' > hello.cj
main() {
    println("Hello from cjcj!")
}
EOF

cjc -O2 hello.cj -o hello
./hello
```

输出 `Hello from cjcj!` 即表示安装成功。

---

## 卸载与更新

由于 `cjcj` SDK 是完全自包含的可重定位目录：

- **卸载**：直接删除解压目录（例如 `rm -rf "$HOME/.local/cjcj"` 或删除 `C:\cjcj`），并移除 shell 配置文件或系统环境变量中对应的配置项即可。
- **更新**：删除旧版本目录（或解压到新的版本目录），按上述步骤重新 `source envsetup.sh`（或更新 `CANGJIE_HOME`）即可平滑切换版本。
