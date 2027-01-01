# cjcj-libs 构建脚本库

[cjcj-libs](https://github.com/cjcj-dev/cjcj-libs) 是一组供 [cjpm 构建脚本](cjpm_build_script.md) 使用的仓颉库。它们在宿主上运行，读取 `cjpm` 的环境变量，通过标准输出向 `cjpm` 提交指令。编译 C、构建 CMake 工程或查询系统库时，仍需安装相应的外部工具。

| 任务 | 选用的包 |
| --- | --- |
| 读取构建配置、传递编译条件、生成文件 | [build_env](#build_env)、[fs_glob](#fs_glob) |
| 编译本地源码、复用已有工程、查找系统库 | [cc](#cc)、[cmake](#cmake)、[ninja](#ninja)、[pkg_config](#pkg_config)、[vcpkg](#vcpkg) |
| 判断目标平台、定位宿主工具、拆分参数 | [target_lexicon](#target_lexicon)、[which](#which)、[shlex](#shlex) |
| 探测编译器支持的选项和语言特性 | [autocfg](#autocfg) |
| 从 C 头文件生成仓颉声明 | 社区工具 [cjbind](https://github.com/cjbind/cjbind) |

## 准备示例工程

使用 `cjcj v0.0.11` 的 `cjpm`。在同一父目录下准备 `cjcj-libs` 和 `tinyapp`，在 `tinyapp` 中执行后续命令：

```shell
git clone https://github.com/cjcj-dev/cjcj-libs.git
mkdir tinyapp
cd tinyapp
cjpm init
```

以下是 `tinyapp/cjpm.toml` 的完整配置。表中列出十一个包，实际项目只需保留脚本直接导入的包。使用前确认所选源码版本包含对应的 `packages/<包名>/cjpm.toml`；若缺少某个包，请先删除未用的依赖行，或切换到包含该包的版本。团队构建应固定源码版本。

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
cmake = { path = "../cjcj-libs/packages/cmake" }
pkg_config = { path = "../cjcj-libs/packages/pkg_config" }
fs_glob = { path = "../cjcj-libs/packages/fs_glob" }
target_lexicon = { path = "../cjcj-libs/packages/target_lexicon" }
which = { path = "../cjcj-libs/packages/which" }
shlex = { path = "../cjcj-libs/packages/shlex" }
autocfg = { path = "../cjcj-libs/packages/autocfg" }
ninja = { path = "../cjcj-libs/packages/ninja" }
vcpkg = { path = "../cjcj-libs/packages/vcpkg" }
```

每节的仓颉代码都是一份独立的 `build.cj`，放在 `cjpm.toml` 旁边，**不要拼接多个 `main`**。保留 `cjpm init` 生成的 `src/main.cj`，用 `cjpm build -V` 检查构建。涉及 `native` 的示例使用[入门示例中的 tiny.h 和 tiny.c](cjpm_build_script.md#从-c-函数得到-42)。其中 `cc`、`cmake` 和 `fs_glob` 都会链接 `tiny`，也可以配合入门示例的 `src/main.cj` 执行 `cjpm run`，预期输出 `42`。

## build_env

用 `build_env` 读取[构建环境](cjpm_build_script.md#输入环境变量)，用同名辅助函数代替手写指令。下面在输出目录生成版本文件，把路径传给编译器，并为 64 位目标设置 `wide_pointer=true`：

```cangjie
import build_env.*
import fs_glob.writeIfChanged

main(): Int64 {
    let file = outDir().join("version.txt")
    writeIfChanged(file, "${pkgName()} ${pkgVersion()}\n")
    cjcEnv("TINY_VERSION_FILE", file.toString())
    if (targetPointerWidth() == 64) {
        cjcCfg("wide_pointer")
    }
    rerunIfChanged("cjpm.toml")
    0
}
```

`outDir()` 和 `manifestDir()` 返回 `Path`。`host()`、`target()`、`targetOs()`、`targetArch()`、`targetEnv()` 和 `targetFamily()` 返回字符串。`numJobs()`、`targetPointerWidth()` 返回整数，`isDebug()`、`isUnix()`、`isWindows()` 返回布尔值。`profile()` 和 `optLevel()` 可用于选择外部工具的构建选项。

`cjcPath()`、`sdkRoot()` 用于定位编译器和 SDK。必需变量缺失或格式错误时会抛出 `BuildEnvException`。`arPath()`、`manifestLinks()` 和 `dep("tiny-sys", "include.dir")` 返回可选值，最后一个调用读取 `DEP_TINY_SYS_INCLUDE_DIR`。需要传递该值时参见[模块间传递元数据](cjpm_build_script.md#模块间传递元数据)。

`effectiveTarget()` 优先返回 `CJPM_TARGET`，未设置时返回 `TARGET`。`targetEndian()` 返回 `little` 或 `big`，没有 `CJPM_CFG_TARGET_ENDIAN` 时由目标三元组推导。`cjcPath()` 依次读取 `CJPM_CJC` 和 `CJC`；`cjpmPath()` 和 `cjpmTarget()` 在变量缺失时返回 `None`。

## cc

对于少量 C、C++ 或汇编文件，可以直接生成静态库，无需新建 CMake 工程：

```cangjie
import cc.Build

main(): Int64 {
    Build().file("native/tiny.c")
        .include("native")
        .define("TINY_OFFSET", "7")
        .std("c11")
        .flagIfSupported("-fno-semantic-interposition")
        .compile("tiny")
    0
}
```

`compile("tiny")` 返回静态库路径，在 Linux 上生成 `OUT_DIR/libtiny.a`，同时输出 `link-search`、`link-lib` 及源文件、非系统头文件和相关环境变量的重跑指令。即使脚本重跑，编译器、命令与输入内容未变的对象文件仍可复用。失败时 `compile` 输出 `cjpm::error` 并抛出 `CcException`；要自行决定是否回退，用 `tryCompile` 匹配 `Compiled(path)` 或 `Failed(exception)`。

多个源文件可用 `.files([...])`。编译 C++ 时添加 `.cpp(true)`，默认链接目标的 C++ 运行库；用 `.cppLinkStdlib(name)` 覆盖，传空字符串可禁用。向仓颉暴露的 C++ 函数应使用 `extern "C"` 导出。

交叉编译时，`.compiler(...)` 优先于环境变量。以 `aarch64-linux-gnu` 为例，依次检查 `CC_aarch64-linux-gnu`、`CC_aarch64_linux_gnu`、`TARGET_CC`（本机构建为 `HOST_CC`）、`CC`。`CXX`、`AR`、`CFLAGS` 和 `CXXFLAGS` 也支持按目标配置。没有指定工具时可由库探测 SDK、带目标前缀的 GCC 或 Clang。Windows 目标使用 MinGW，不支持 MSVC。

`.emitMetadata(false)` 关闭链接和重建指令，`.staticFlag(true)` 传入 `-static`，`.object(path)` 把已编译的目标文件加入静态库。汇编源码会忽略 `-std=` 和警告选项，但保留 `-Wa,` 与 `-Wp,`。

## cmake

已有 `CMakeLists.txt` 时，先确认工程能安装库。例如，在 `native/CMakeLists.txt` 中写入：

```cmake
cmake_minimum_required(VERSION 3.16)
project(tiny LANGUAGES C)
add_library(tiny STATIC tiny.c)
install(TARGETS tiny ARCHIVE DESTINATION lib)
install(FILES tiny.h DESTINATION include)
```

安装 CMake、C 编译器和 Ninja 或 Make。`build.cj` 使用安装前缀下的 `lib`，无需猜测构建树中归档文件的位置：

```cangjie
import build_env.*
import cmake.Config

main(): Int64 {
    rerunIfChanged("native")
    for (name in ["CC", "CFLAGS", "CMAKE_GENERATOR", "CMAKE_TOOLCHAIN_FILE"]) {
        rerunIfEnvChanged(name)
    }
    let prefix = Config("native").define("BUILD_SHARED_LIBS", "OFF").build()
    linkSearch(prefix.join("lib"), kind: SearchKind.Native)
    linkLib("tiny", kind: LinkKind.Static)
    0
}
```

`build()` 默认配置、编译并执行 `install`，返回安装前缀（默认 `OUT_DIR`）。若模块设置了 `links`，还会导出 `root` 元数据。**重跑条件和链接指令由脚本指定**。如工程读取目录外的工具链文件，也要登记文件本身。切换生成器时使用新的 `--target-dir`，避免沿用旧的 CMake 缓存。

用 `.profile("Release")` 覆盖由 `OPT_LEVEL` 和 `DEBUG` 推导的构建类型。`.buildTarget(name)` 改为构建指定目标，`.noBuildTarget(true)` 只构建默认目标，两者都不保证有安装产物。交叉构建可通过 `.define("CMAKE_TOOLCHAIN_FILE", path)` 指定工具链文件。

`.undefine(name)` 传入 `-U`，并取消先前设置的值和本库的默认值；`.asmflag(flag)` 设置汇编选项。`CMAKE_SYSROOT` 可以用 `.define(...)` 或同名环境变量设置，后者支持按目标区分。`.alwaysConfigure(false)` 在构建目录已配置时跳过配置步骤，此时改动的选项不会生效。

## ninja

用 `ninja` 执行工程中已有的 Ninja、Make 或 NMake 构建文件。下例在 `native` 目录构建目标 `demo`，一个目标失败后继续构建不依赖它的目标：

```cangjie
import ninja.*

main(): Int64 {
    Runner().dir("native").target("demo").env("MODE", "release").keepGoing(true).run()
    0
}
```

脚本实际执行 `ninja -j<NUM_JOBS> -k 0 demo`。`Runner(tool: Tool.Make)` 和 `Runner(tool: Tool.NMake)` 切换工具，可执行文件取自 `NINJA`、`MAKE` 或 `NMAKE`，也可用 `.program(path)` 指定。

- `.jobs(n)` 覆盖 `NUM_JOBS`；两者都没有时使用单任务。NMake 不支持 `-j`，因此不传该选项。
- `.buildFile(path)`、`.keepGoing(true)` 和 `.dryRun(true)` 会转换成所选工具的选项：Ninja 为 `-f`、`-k 0`、`-n`，Make 为 `-f`、`-k`、`-n`，NMake 为 `/F`、`/K`、`/N`。
- `.arg(flag)`、`.args([...])` 传入其他参数，`.env(name, value)` 只修改子进程的环境变量。
- `.command()` 返回将要执行的程序和参数，不会启动进程。

`run()` 返回 `CommandOutput`。退出码非零或程序无法启动时抛出 `BuildException`，消息中包含完整命令；命令已经运行时还包含退出码和输出。此包不输出链接指令，需要时由脚本调用 [build_env](#build_env) 的函数。

## pkg_config

如果系统已经安装本地库，优先查询其 `.pc` 文件。先在宿主执行 `pkg-config --modversion zlib`，确认 `pkg-config` 和 zlib 开发包可用。此例要求 zlib 至少为 1.2，缺失时中止构建：

```cangjie
import build_env.{cjcEnv, error}
import pkg_config.{Config, PkgConfigException}

main(): Int64 {
    try {
        let zlib = Config().atleastVersion("1.2").probe("zlib")
        cjcEnv("TINY_ZLIB_VERSION", zlib.version)
    } catch (e: PkgConfigException) {
        error("无法使用 zlib：${e.message}")
        return 1
    }
    0
}
```

`probe` 成功时自动输出链接指令。返回的 `Library` 包含 `libs`、`linkPaths`、`includePaths`、`defines`、`frameworks`、`frameworkPaths` 和 `version` 等。例如，编译使用 zlib 头文件的 C 源码时，可把 `zlib.includePaths` 传给 `Build().includes(...)`。同时使用两个 `Config` 时，可写 `import cmake.Config as CMakeConfig`。

- `exactVersion` 限定精确版本；`rangeVersion("1.2", "2.0")` 包含下界、不含上界。多次设置以最后一次为准。
- `.statik(true)` 或 `ZLIB_STATIC` 请求静态链接，不保证所有系统库都有可用的静态归档。`ZLIB_NO_PKG_CONFIG` 可禁用该探测。
- 交叉编译时设置目标专用的 `PKG_CONFIG` 或 `PKG_CONFIG_SYSROOT_DIR`，并确保 `.pc` 搜索路径指向目标库。异常的 `reason` 可区分 `Disabled`、`CrossCompilation`、`NotInstalled` 和 `NotFound`。

返回值的 `cflags` 保留全部编译选项，可以直接传给 C 编译器。`.emitMetadata(false)`（同 `cjpmMetadata`、`cargoMetadata`）关闭链接指令，`.envMetadata(false)` 关闭环境变量的重建指令。

## vcpkg

用 `vcpkg` 查找已经由 vcpkg 安装的库。先设置 `VCPKG_ROOT`，再传入链接名，例如 `libz.a` 对应 `z`：

```cangjie
import vcpkg.Config
import build_env.cjcEnv

main(): Int64 {
    let z = Config().dynamic(false).findLibrary("z")
    cjcEnv("ZLIB_INCLUDE", z.includeDir.toString())
    0
}
```

上例优先查找静态库，成功后输出 `link-search` 和 `link-lib`。返回值包含 `triplet`、`includeDir`、`linkFile`、`binDir`（DLL 目录）和 `kind`（库类型）。此包不安装端口，也不解析传递依赖。

triplet 的选择顺序如下：

1. `.triplet(name)`。
2. `VCPKG_TARGET_TRIPLET`。
3. `VCPKG_DEFAULT_TRIPLET`。交叉编译时，只有它与目标平台一致才会采用。
4. 由 `CJPM_TARGET` 或 `TARGET` 推导，并依次尝试该平台的动态和静态 triplet：

| 目标 | 首选 triplet |
| --- | --- |
| `x86_64-unknown-linux-gnu`、`aarch64-unknown-linux-gnu` | `x64-linux`、`arm64-linux` |
| `x86_64-apple-darwin`、`aarch64-apple-darwin` | `x64-osx`、`arm64-osx` |
| `x86_64-w64-mingw32` | `x64-mingw-dynamic` |
| `x86_64-pc-windows-msvc` | `x64-windows` |

`.dynamic(true)` 或 `.dynamic(false)` 指定优先动态库还是静态库，未指定时读取 `VCPKG_DYNAMIC`（`1` 或 `0`），都没有时优先动态库。`.debug(true)` 改查 `debug/lib`，`.installedDir(path)` 改用清单模式的 `vcpkg_installed` 目录。`.emitMetadata(false)` 关闭链接指令，`.envMetadata(true)` 输出环境变量的重建指令。找不到库时抛出 `VcpkgException`，不会改用宿主的库。

## fs_glob

源文件分散在多个目录时，按模式收集它们，再把公开头文件按原有目录结构复制到输出目录：

```cangjie
import build_env.*
import cc.Build
import fs_glob.{glob, stageFiles}

main(): Int64 {
    let native = manifestDir().join("native")
    rerunIfChanged(native)
    let sources = glob(native, "**/*.{c,S}")
    Build().files(sources).include(native).compile("tiny")
    stageFiles(native, "**/*.h", to: outDir().join("include"))
    0
}
```

`glob` 返回按路径排序的结果，不跟随指向目录的符号链接。`*` 和 `?` 匹配单层名称，`**` 可跨任意层目录，还支持 `[a-z]`、`[!a-z]` 和 `{c,S}` 等模式。这里额外监视 `native` 目录，因为 `cc` 只能登记上次编译已知的文件，无法预知将来新增的源文件。

`ensureDir` 会创建缺失的父目录。`atomicWrite` 先写临时文件再改名；`writeIfChanged`、`copyIfChanged` 在内容相同时保留文件时间戳。`stageFiles` 适合分发头文件，不要把输出目录放在匹配的输入目录内。

模式还支持 `[^a-z]` 和反斜杠转义。单参数的 `glob(pattern)` 接受绝对路径，或相对当前工作目录的模式；`matchPattern(pattern, path)` 只匹配字符串，不访问文件系统。`emitRerunIfChanged(root, pattern)` 为每个匹配的文件输出 `rerun-if-changed`，之后新增的文件不会触发重建。无法读取的目录会被跳过。

## target_lexicon

当工具需要的是 SDK 目录名而不是三元组时，用 `Triple.parse` 解析 `TARGET`。下面把目录名和目标动态库文件名写到 `OUT_DIR/target.txt`，便于检查打包配置：

```cangjie
import build_env.{target, outDir, error}
import fs_glob.writeIfChanged
import target_lexicon.Triple

main(): Int64 {
    let name = target()
    if (let Some(t) <- Triple.parse(name)) {
        let library = t.dylibPrefix() + "tiny" + t.dylibSuffix()
        writeIfChanged(outDir().join("target.txt"), "${t.cangjieTargetDir()}\n${library}\n")
        return 0
    }
    error("无法识别目标：${name}")
    1
}
```

例如，`x86_64-unknown-linux-gnu` 对应 `linux_x86_64_cjnative` 和 `libtiny.so`。`toString()` 保留原拼写，比较时使用 `arch`、`os`、`environment` 等字段或 `isWindows()`、`isDarwin()`、`isUnix()`、`isWasm()`。`pointerWidth()` 返回位数，`exeSuffix()` 和 `staticlibSuffix()` 返回相应后缀。

`Triple.parse` 和 `parse` 都可能返回 `None`。能解析不代表 SDK 已安装，也不代表该目标支持动态加载。选择**宿主工具**的文件名时应解析 `host()`，不要使用 `target()`。

`Triple.fromEnv()` 依次读取 `CJPM_TARGET` 和 `TARGET`，`Triple.host()` 返回编译脚本时的宿主平台（musl 也报告为 `gnu`）。`exeName`、`dylibName` 和 `staticlibName` 生成完整文件名，`pointerWidth()` 和 `endianness()` 返回指针宽度和字节序。

## which

在执行外部工具前确认它能在宿主上运行。下面查找 CMake 并检查版本命令的退出状态，不需要本地 CMake 工程：

```cangjie
import build_env.{error, rerunIfEnvChanged, runCommand}
import which.which

main(): Int64 {
    rerunIfEnvChanged("PATH")
    rerunIfEnvChanged("PATHEXT")
    if (let Some(tool) <- which("cmake")) {
        let result = runCommand(tool, ["--version"])
        if (result.success) {
            return 0
        }
        error("${tool} 执行失败：${result.stderr}")
    } else {
        error("宿主 PATH 中找不到 cmake")
    }
    1
}
```

`which` 返回第一个匹配项的绝对路径或 `None`；`whichAll` 按搜索顺序返回所有匹配路径。传入显式路径会绕过 `PATH`。可用 `which("ar", path: "/opt/cross/bin:/usr/bin")` 限定 POSIX 搜索目录。Windows 按 `PATHEXT` 顺序尝试扩展名，可用 `pathExt: ".EXE;.CMD"` 覆盖。交叉编译也遵循宿主的搜索规则。

`whichIn(name, path, cwd)` 和 `whichAllIn` 以 `cwd` 为起点解析相对名称和 `path` 中的相对目录，适合查找随工程提供的工具。

## shlex

环境变量可能包含带空格的目录，不能简单地按空格切分。以下脚本接受例如 `TINY_FLAGS="-I'include dir' -O2"` 的输入，生成可复查的 POSIX 参数字符串：

```cangjie
import std.env.getVariable
import build_env.{outDir, error, rerunIfEnvChanged}
import fs_glob.writeIfChanged
import shlex.{split, tryJoin}

main(): Int64 {
    rerunIfEnvChanged("TINY_FLAGS")
    let flags = getVariable("TINY_FLAGS") ?? "-I'include dir' -O2"
    if (let Some(args) <- split(flags)) {
        let line = tryJoin(args).getOrThrow()
        writeIfChanged(outDir().join("flags.txt"), line + "\n")
        return 0
    }
    error("请检查 TINY_FLAGS 的引号和转义字符")
    1
}
```

默认输入拆成两个参数：`-Iinclude dir` 和 `-O2`。`split` 识别 POSIX 引号、转义、续行和注释，不展开变量和通配符，也不执行命令。引号未闭合、末尾悬空的转义符或 NUL 会使其返回 `None`。调用 `runCommand` 等接口时直接传参数数组，无需拼成命令。

单个参数用 `tryQuote`，参数列表用 `tryJoin`，包含 NUL 时返回 `None`。抛异常的版本 `` `quote` `` 必须用反引号包围仓颉关键字。`quoteWindows` 只编码 `CommandLineToArgvW` 规则下程序名之后的一个参数，不用于 `cmd.exe` 或 PowerShell 转义。

`split(line, comments: false)` 把 `#` 当作普通字符。`joinWindows(args)` 用同样的规则连接多个参数，不包括程序名。

## autocfg

用 `autocfg` 试编译一小段源码，根据结果设置编译条件：

```cangjie
import autocfg.*
import build_env.cjcEnv

main(): Int64 {
    let cj = AutoCfg()
    cjcEnv("DEMO_COMPILER", cj.version())
    cj.emitFlagCfg("-O2", "has_o2")
    cj.probeVersion("1.1.0", cfg: "since_1_1")
    cj.probeImport("std.collection.ArrayList", cfg: "has_array_list")
    cj.probe("package probe\npublic func f(): ?Int64 { Some(1) }", cfg: "has_option")
    let c = AutoCfg(compiler: Compiler.Cc)
    c.probe("_Static_assert(sizeof(int) >= 4, \"int\");", flags: ["-std=c11"], cfg: "has_int32")
    0
}
```

探测返回 `Bool`，只有成功且指定了条件名时才输出 `cjpm::cjc-cfg=...`。临时文件放在 `OUT_DIR` 下的独立目录中，结束后删除；探测不会运行编译出的程序，也不会把选项加入正式构建。

| 函数 | 用途 |
| --- | --- |
| `probe(source, flags:, cfg:)` | 编译完整源码 |
| `probeFlag(flag, cfg:)`、`emitFlagCfg(flag, cfg)` | 检查编译选项 |
| `probeVersion(minimum, cfg:)` | 比较编译器版本，只看数字部分，`1.3.0-alpha` 满足 `1.3.0` |
| `probeImport(path, cfg:)` | 检查仓颉包或 C 头文件是否可用 |
| `emitCfg(key, value:)` | 不探测，直接输出条件 |

仓颉编译器依次取 `CJPM_CJC`、`CJC` 和 `cjc`。`AutoCfg(compiler: Compiler.Cc)` 探测 C 编译器，工具链的选择规则与 [cc](#cc) 相同。目标平台默认取 `CJPM_TARGET` 或 `TARGET`，可用 `AutoCfg(target: ...)` 覆盖。

## 生成 C 绑定

cjcj-libs 不提供绑定生成。从 C 头文件生成仓颉 FFI 声明时，请使用社区工具 [cjbind](https://github.com/cjbind/cjbind)。生成声明不等于编译或链接：对照目标 ABI 核对声明后，仍需用 [cc](#cc) 等包构建并链接 C 实现。
