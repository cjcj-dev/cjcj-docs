# 部署仓颉运行时

为了使仓颉可执行程序能够在不同的操作系统环境中正常运行，仓颉语言提供了一套运行时（`runtime`）环境。该运行时环境为仓颉可执行程序提供分代并发 ZGC 垃圾回收、全平台统一 M:N 轻线程调度、原生异步网络栈以及其他系统资源访问能力。

安装完整的仓颉工具链包含了编译环境和运行时的安装（详情请参见 [安装与环境配置](../first_understanding/install.md)）。如果不需要编译代码，仅仅是运行动态链接的可执行程序，也可以在目标环境中独立部署运行时动态库。自 `v0.0.9` 起，纯仓颉自举运行时（`cjcj-runtime`）与标准库（`std.*`）均已彻底移除对外部 `libboundscheck` 的依赖（部署或自定义链接脚本不再需要分发 `libboundscheck.so` / `.dylib` / `.dll`），同时全部 11 个原生目标统一运行在 M:N 调度器上（历史 1:1 线程回退模式已移除），部署时只需拷贝 SDK 中的 `runtime/lib/<platform>_cjnative` 目录即可。

**值得注意的是**，编译时使用 [全静态链接](../Appendix/compile_options.md#--static) 仓颉库（或 `--static-std` 静态链接标准库），运行时模块会在编译时直接嵌入到可执行文件中，无需在目标环境额外配置动态库路径。

## Linux

1. 从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 下载适配平台架构的 `cjcj` 发布包：

    - `cjcj-0.0.10-linux-x64.tar.gz`：适用于 x86_64 架构 Linux 系统。
    - `cjcj-0.0.10-linux-aarch64.tar.gz`：适用于 aarch64 架构 Linux 系统。

2. 将下载的安装包解压到合适的目录。解压后的 `cangjie/runtime` 目录存放了仓颉 `runtime` 的全部动态库。

3. 在运行环境执行如下命令完成 `runtime` 的部署（将 `${CANGJIE_HOME}` 修改为 `cangjie` 目录所在路径，`${hw_arch}` 修改为 `x86_64` 或 `aarch64`）：

    ```bash
    export LD_LIBRARY_PATH=${CANGJIE_HOME}/runtime/lib/linux_${hw_arch}_cjnative:${LD_LIBRARY_PATH}
    ```

## macOS

1. 从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 下载适配平台架构的 `cjcj` 发布包：

    - `cjcj-0.0.10-darwin-arm64.tar.gz`：适用于 Apple Silicon (aarch64) macOS 系统。
    - `cjcj-0.0.10-darwin-x64.tar.gz`：适用于 Intel (x86_64) macOS 系统。

2. 解压至合适的目录，定位其中的 `cangjie/runtime` 目录。

3. 在运行环境执行如下命令完成 `runtime` 的部署（`${hw_arch}` 为 `aarch64` 或 `x86_64`）：

    ```bash
    export DYLD_FALLBACK_LIBRARY_PATH=${CANGJIE_HOME}/runtime/lib/darwin_${hw_arch}_cjnative:${DYLD_FALLBACK_LIBRARY_PATH}
    ```

## Windows

1. 从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 下载 `cjcj-0.0.10-windows-x64.zip`。

2. 解压至合适的目录，定位其中的 `cangjie\runtime` 目录。

3. 按所用命令行环境将运行时库目录加入 `PATH`（将 `${CANGJIE_HOME}` 修改为 `cangjie` 目录所在路径）：

    - 若使用 Windows 命令提示符（CMD）环境，请执行：

        ```cmd
        set "PATH=${CANGJIE_HOME}\runtime\lib\windows_x86_64_cjnative;%PATH%"
        ```

    - 若使用 PowerShell 环境，请执行：

        ```powershell
        $env:PATH = "${CANGJIE_HOME}\runtime\lib\windows_x86_64_cjnative;" + $env:Path
        ```

    - 若使用 Git Bash / MSYS2 环境，请执行：

        ```bash
        export PATH="${CANGJIE_HOME}/runtime/lib/windows_x86_64_cjnative:${PATH}"
        ```
