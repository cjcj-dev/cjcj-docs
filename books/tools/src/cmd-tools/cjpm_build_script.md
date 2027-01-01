# cjpm 构建脚本：build.cj

从 `cjcj v0.0.11` 开始，`cjpm` 支持 Cargo 风格的构建脚本。需要在编译仓颉源码前生成文件、编译 C/C++ 或探测系统库时，把这些步骤写进模块的 `build.cj`。使用者仍然只需执行 `cjpm build` 或 `cjpm run`。

## 从 C 函数得到 42

准备支持该协议的 `cjpm`、宿主 SDK、C 编译器和归档工具（如 `cc` 和 `ar`）。将 [cjcj-libs](https://github.com/cjcj-dev/cjcj-libs) 的源码放在 `tinyapp` 旁边。以下路径都以 `tinyapp` 为起点：

```text
├── cjcj-libs/packages/    # 本例用到 build_env 和 cc
└── tinyapp/
    ├── cjpm.toml
    ├── build.cj
    ├── native/
    │   ├── tiny.c
    │   └── tiny.h
    └── src/main.cj
```

在 `cjpm.toml` 中把脚本所用的库列在 `[build-dependencies]` 下：

```toml
[package]
name = "tinyapp"
version = "1.0.0"
cjc-version = "1.1.0"
output-type = "executable"
build = "build.cj"

[build-dependencies]
build_env = { path = "../cjcj-libs/packages/build_env" }
cc = { path = "../cjcj-libs/packages/cc" }
```

`native/tiny.h` 声明函数，`native/tiny.c` 实现它。用固定宽度整数与仓颉的 `Int32` 对应：

```c
// native/tiny.h
#include <stdint.h>
int32_t tiny_answer(int32_t n);
```

```c
// native/tiny.c
#include "tiny.h"
#ifndef TINY_OFFSET
#define TINY_OFFSET 7
#endif

int32_t tiny_answer(int32_t n) {
    return n + TINY_OFFSET;
}
```

`build.cj` 在宿主上运行。`cc` 把 `tiny.c` 编译成目标平台的静态库，输出源文件、头文件的检查指令和链接指令。脚本自己读取的环境变量也要登记：

```cangjie
import std.env.getVariable
import build_env.rerunIfEnvChanged
import cc.Build

main(): Int64 {
    rerunIfEnvChanged("TINY_EXTRA")
    let build = Build().file("native/tiny.c")
    if (getVariable("TINY_EXTRA") == Some("1")) {
        build.define("TINY_OFFSET", "8")
    }
    build.compile("tiny")
    0
}
```

`src/main.cj` 只需声明并调用 C 函数，无需导入脚本的依赖：

```cangjie
package tinyapp

foreign func tiny_answer(n: Int32): Int32

main() {
    let answer = unsafe { tiny_answer(35) }
    println(answer)
}
```

在 `tinyapp` 目录执行以下命令（以 POSIX shell 为例）。第一次不设置 `TINY_EXTRA`：

```shell
cjpm run                  # 42
cjpm build -V             # 输入不变，复用脚本指令
TINY_EXTRA=1 cjpm run     # 43
```

## 配置与执行顺序

`[package]` 中的 `build` 可以指定相对于模块根目录的路径，如 `build = "tools/prepare.cj"`。省略时自动查找与 `cjpm.toml` 同级的 `build.cj`。设置 `build = false` 可禁用本模块的脚本；`cjpm build --skip-script` 则跳过本次构建中当前模块及依赖模块的脚本。跳过脚本也会失去它提供的链接参数，因此依赖本地库的项目可能无法链接。

1. `cjpm` 解析依赖，先处理被依赖模块，再处理使用它的模块。这样下游脚本启动时就能看到上游的元数据。
2. `cjpm` 为宿主平台 `HOST` 编译 `[build-dependencies]` 和脚本。脚本依赖的写法与 [普通依赖](cjpm_manual.md#dependencies) 相同，但作用域独立。若 `src` 中也要导入同一个包，需在 `[dependencies]` 中另行声明。
3. `cjpm` 创建本模块的 `OUT_DIR`，准备环境变量。首次构建或输入变化时运行脚本，缓存命中时直接读取上次成功的指令。
4. `cjpm` 根据指令扫描、编译目标平台 `TARGET` 的仓颉包。链接可执行文件或动态库时，还会收集依赖模块要求的本地库。

脚本是宿主上可执行的程序。构建第三方模块前应检查其脚本与构建依赖。将生成物放入 `OUT_DIR`，不要依赖调用者的工作目录，也不要假定输出目录每次都为空。

> **与旧版钩子的区别**：指定脚本路径、设置 `links`、声明 `[build-dependencies]` 或在脚本源码中直接写出 `cjpm::` 指令，都可启用指令模式。新脚本可直接定义 `main()`，无需分派命令行参数。若仅通过辅助库输出指令，建议显式配置脚本路径或构建依赖。已有按命令分派的脚本参见[命令前后钩子](cjpm_manual.md#命令前后钩子)。

## 输入环境变量

可以用 `std.env.getVariable("OUT_DIR").getOrThrow()` 读取必需值，也可以使用 [build_env](cjcj_libs.md#build_env) 的类型化接口。可选变量缺失时应处理 `None`。

| 变量 | 含义 |
| --- | --- |
| `OUT_DIR` | `cjpm` 在构建产物目录下为本模块创建的输出目录，值为绝对路径。 |
| `CJPM_MANIFEST_DIR` | 本模块 `cjpm.toml` 所在目录，也是相对输入路径的基准。 |
| `CJPM_MANIFEST_LINKS` | `[package]` 的 `links` 值，仅在声明时提供。 |
| `CJPM_PKG_NAME`、`CJPM_PKG_VERSION` | 模块名称、版本号。 |
| `HOST`、`TARGET` | 运行脚本的宿主三元组、生成产物的目标三元组，例如 `x86_64-unknown-linux-gnu`。 |
| `NUM_JOBS` | 最大并行任务数，十进制字符串，可通过 `-j <N>` 指定。 |
| `OPT_LEVEL` | 优化级别：`0`、`1`、`2`、`3`、`s` 或 `z`。 |
| `DEBUG`、`PROFILE` | 调试构建为 `true`、`debug`，发布构建为 `false`、`release`。 |
| `CJPM_CJC` | `cjpm` 为目标模块选定的仓颉编译器路径。 |
| `CJPM_AR` | 归档工具，如 `ar` 或 `llvm-ar`，能够确定时提供。 |
| `CJPM_SDK_ROOT` | 当前 SDK 根目录，取自 `CANGJIE_HOME`。 |
| `DEP_<LINKS>_<KEY>` | 直接依赖通过 `metadata` 导出的值，见[模块间传递元数据](#模块间传递元数据)。 |

下列变量描述**目标**而非宿主。例如，在 Linux 上为 Windows 生成库时，应根据 `CJPM_CFG_WINDOWS` 选择 Windows 的源文件，而在 Linux 上运行工具。

| 变量 | 取值 |
| --- | --- |
| `CJPM_CFG_TARGET_OS` | `linux`、`macos`、`ios`、`windows`、`android`、`ohos`、`wasi` 或 `none` |
| `CJPM_CFG_TARGET_ARCH` | 例如 `x86_64`、`aarch64`、`arm`、`wasm32` |
| `CJPM_CFG_TARGET_ENV` | `gnu`、`musl`、`msvc`、`mingw`、`sim` 或空字符串 |
| `CJPM_CFG_TARGET_FAMILY` | `unix`、`windows` 或 `wasm` |
| `CJPM_CFG_TARGET_POINTER_WIDTH` | 指针位宽 `32` 或 `64` |
| `CJPM_CFG_UNIX`、`CJPM_CFG_WINDOWS` | 属于相应平台族时设置为 `1`，否则不设置。 |

## 标准输出指令

每条指令独占一行，从行首写 `cjpm::`，也兼容 `cjpm:`。例如，已有 `libtiny.a` 位于 `OUT_DIR` 时，以下脚本只负责告诉链接器到哪里找它：

```cangjie
import std.env.getVariable

main() {
    let dir = getVariable("OUT_DIR").getOrThrow()
    println("cjpm::link-search=native=${dir}")
    println("cjpm::link-lib=static=tiny")
}
```

下表的方括号表示可选部分。每个参数各输出一行，不要把整条 shell 命令放进一个参数。

| 指令 | 作用 |
| --- | --- |
| `cjpm::rerun-if-changed=<路径>` | 检查文件或递归检查目录。接受绝对路径或相对于 `CJPM_MANIFEST_DIR` 的路径。 |
| `cjpm::rerun-if-env-changed=<变量名>` | 检查调用 `cjpm` 时的环境变量。 |
| `cjpm::link-search=[类型=]<路径>` | 添加库搜索目录，类型可为 `native`、`dependency`、`framework` 或 `all`。相对路径以模块根目录为准。 |
| `cjpm::link-lib=[类型=]<库名>` | 链接指定库，类型可为 `static`、`dylib` 或 `framework`。兼容 `cjpm::rustc-link-lib`。 |
| `cjpm::link-arg=<参数>` | 通过 `--link-option` 向链接器传递一个参数。 |
| `cjpm::cjc-arg=<参数>` | 给编译当前模块的 `cjc` 添加一个参数。 |
| `cjpm::cjc-cfg=<键>[=<值>]` | 自定义条件编译，如 `backend=tiny` 对应 `--cfg "backend=tiny"`；省略值时为 `true`。 |
| `cjpm::cjc-env=<变量名>=<值>` | 设置当前模块的 `cjc` 进程环境，不设置应用程序运行时的环境。 |
| `cjpm::metadata=<键>=<值>` | 将元数据提供给直接依赖本模块的构建脚本，需配置 `links`。 |
| `cjpm::warning=<消息>` | 向标准错误输出警告，继续构建。 |
| `cjpm::error=<消息>` | 向标准错误输出错误，即使脚本返回 `0` 也终止构建。 |

未知指令会产生警告。指令格式错误、脚本编译失败、未捕获异常或非零退出码都会导致构建失败。子工具的普通日志不要加指令前缀。

## 增量缓存

`cjpm` 把上次成功运行的输入记录和指令保存在 `OUT_DIR/.cjpm-build-out.json`。命中后跳过脚本执行，重新应用指令，包括警告。**看到同一条警告不代表脚本又执行了一次**，可用 `cjpm build -V` 查看是否命中以及重跑原因。脚本缓存独立于仓颉源码的 `-i` 增量编译选项。

- **没有任何重跑指令**：默认检查本模块内的文件，排除构建产物、脚本缓存、`.git`、`cjpm.lock` 和嵌套模块等。
- **输出任意一条重跑指令**：改为只检查列出的文件、目录和外部环境变量。可重复输出，两类条件取并集。只登记环境变量也会关闭默认的全模块检查。
- **始终参与检查**：脚本可执行文件和 `cjpm` 提供的构建环境（如目标、优化级别、依赖元数据）发生变化也会重跑。仅改变 `NUM_JOBS` 不会触发重跑。

手工编译上例的 C 文件时，应至少登记下面的输入。新增文件也会改变源文件列表时，可改为登记整个 `native` 目录。不要登记包含输出的目录，否则写入产物本身就可能使缓存失效。

```text
cjpm::rerun-if-changed=native/tiny.c
cjpm::rerun-if-changed=native/tiny.h
cjpm::rerun-if-env-changed=CC
cjpm::rerun-if-env-changed=TINY_EXTRA
```

此时只修改 `src/main.cj` 可以复用静态库；修改 `tiny.h` 或切换 `TINY_EXTRA` 则重跑脚本。若脚本每次都运行，先检查登记的路径是否存在；若手工删了生成物但保留了缓存，执行 `cjpm clean` 后重建。

## 模块间传递元数据

假设 `app` 通过 `[dependencies]` 依赖静态库模块 `tiny_sys`。在 `tiny_sys` 的 `[package]` 中增加 `links = "tiny-sys"`。同一依赖图中不能有两个模块声明相同的 `links`。这个名字是元数据的命名空间，**不会替代** `link-lib`。

在 `tiny_sys/build.cj` 中发布头文件目录：

```cangjie
import std.env.getVariable

main() {
    let root = getVariable("CJPM_MANIFEST_DIR").getOrThrow()
    println("cjpm::metadata=include.dir=${root}/native")
}
```

`cjpm` 把 `links` 和键名中的 ASCII 字母转成大写，保留数字，其余字符替换为 `_`，值原样传递。因此 `app/build.cj` 可以这样读取目录：

```cangjie
import std.env.getVariable

main() {
    let dir = getVariable("DEP_TINY_SYS_INCLUDE_DIR").getOrThrow()
    println("cjpm::rerun-if-changed=${dir}/tiny.h")
}
```

若另一个模块只依赖 `app`，它不会收到 `DEP_TINY_SYS_INCLUDE_DIR`。未声明 `links` 时输出 `metadata` 会得到警告，该条元数据被忽略。

## 交叉编译与自举

`--target` 选择产物平台，`--cjc` 选择编译目标模块的仓颉编译器，`CC` / `CXX` 则由本地库构建工具读取。这三者不能互相替代。编译器选择顺序为 `--cjc <路径>`（或 `--cjc=<路径>`）、`CJPM_CJC`、`CJC`、`PATH` 中的 `cjc`。优先使用绝对路径。

以 POSIX shell 为例，先让宿主 SDK 的 `cjc` 和支持该协议的 `cjpm` 位于 `PATH`。假设 `STAGE1` 指向新构建的 SDK：

```shell
# 用 stage0 的 cjpm 驱动 stage1 的 cjc 构建当前模块
cjpm build --cjc "$STAGE1/bin/cjc" --target-dir target/stage1

# 未设置 CJPM_CJC 时，也可按单次命令指定 CJC
CJC="$STAGE1/bin/cjc" cjpm build --target-dir target/stage1
```

自举标准库或运行时时，宿主 `cjpm` 仍用 `PATH` 中的 `cjc` 编译脚本和构建依赖；找不到宿主编译器时才回退到指定的编译器。指定的编译器本身必须能在宿主运行。

以 Linux 上构建 Windows x64 版 `tinyapp` 为例，准备含 Windows 目标库和 MinGW 启动文件的 SDK。若使用系统安装的 MinGW，且其 `lib` 和 `include` 位于 `/usr/x86_64-w64-mingw32` 下，在 `cjpm.toml` 末尾加上以下配置。其他安装位置请相应替换：

```toml
[target.x86_64-w64-mingw32]
compile-option = "--sysroot=/usr/x86_64-w64-mingw32"
```

再为 `cc` 指定目标 C 编译器：

```shell
CC_x86_64_w64_mingw32=x86_64-w64-mingw32-gcc \
  cjpm build --target x86_64-w64-mingw32 --target-dir target/windows
```

若链接器找不到 `-lmingw32`，检查目标库的搜索目录；若缺少 `crt2.o` 或 `CRT_glob.o`，检查 SDK 的 `third_party/mingw/lib` 是否完整。仅设置 `CC` 不能补齐这些文件。其他目标参见[交叉编译指南](../../guide/compile_and_build/cross_compilation.html)。为不同阶段和目标使用独立的产物目录，不要直接在 `HOST` 上试运行不兼容的目标程序。

## 从 build.py 或 CMakeLists.txt 迁移

1. **列出输入与输出**。把原脚本读取的源码、头文件、配置、环境变量列为重跑条件。将原先固定的 `build/` 路径换成 `OUT_DIR`，从 `CJPM_MANIFEST_DIR` 定位源码。
2. **逐步替换 `build.py`**。若 Python 仍负责生成代码，可先用 [build_env](cjcj_libs.md#build_env) 的 `runCommand` 运行它，显式传入输出目录、检查退出状态，并登记 `build.py` 及模板。将搜集文件、编译归档和查找系统库分别换成 [fs_glob](cjcj_libs.md#fs_glob)、[cc](cjcj_libs.md#cc) 和 [pkg_config](cjcj_libs.md#pkg_config)。不要让 Python 再递归调用同一模块的 `cjpm build`。
3. **保留已有的 `CMakeLists.txt`**。给本地库添加 `install` 规则，改用 [cmake](cjcj_libs.md#cmake) 在脚本中配置、构建和安装。用返回的安装前缀生成 `link-search` 和 `link-lib`。若工程只是在编译几个 C 文件，可直接改用 `cc`。
4. **检查迁移结果**。从干净目录运行 `cjpm run`，核对程序结果；再次 `cjpm build -V` 检查缓存。分别改动一个头文件和一个环境变量，确认都能触发更新后，再移除旧入口及重复的链接选项。

例如，假设原来的 `python3 build.py --out-dir <目录>` 读取 `version.in`，把 `version.txt` 写入指定目录。过渡期只需在 `[build-dependencies]` 引入 `build_env`，用下面的 `build.cj` 代替手工运行 Python 的步骤：

```cangjie
import build_env.*

main(): Int64 {
    rerunIfChanged("build.py")
    rerunIfChanged("version.in")
    rerunIfEnvChanged("PATH")
    let result = runCommand("python3", ["build.py", "--out-dir", outDir().toString()],
        workingDirectory: manifestDir())
    if (!result.success) {
        error("build.py 失败，退出码 ${result.exitCode}")
        return 1
    }
    cjcEnv("TINY_VERSION_FILE", outDir().join("version.txt").toString())
    0
}
```

若版本文件只包含模块名和版本号，可以进一步用 [build_env 与 fs_glob](cjcj_libs.md#build_env) 直接生成，移除对 Python 和 `version.in` 的依赖。
