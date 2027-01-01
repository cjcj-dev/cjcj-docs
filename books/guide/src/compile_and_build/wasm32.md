# WebAssembly (Wasm32) 开发指南

`cjcj` 内置端到端的 **WebAssembly (`wasm32`)** 编译后端与专用运行时，无需依赖外部 Emscripten 工具链即可直接将仓颉代码编译为独立 `.wasm` 核心模块或 WASI 0.2 / 0.3 组件，并在 WASI 宿主（Wasmtime / Node.js 等）或浏览器 / Node.js JS 环境中运行；同时提供纯 ESM 的**浏览器端双模式编译器 SDK**（`cjc-browser-sdk.mjs`），可在浏览器内直接将 `.cj` 源码编译为 `.wasm` 并沙箱执行。

`v0.0.10` 的四个 Wasm32 目标默认使用纯仓颉自举堆（`rt_wasm`）。浏览器和 Node.js 可直接使用 `wasm32-js`。使用 WASI 宿主时，按接口版本选择目标。

- **`wasm32-wasi`（WASI Preview 1）**：内置 **36 个 `std.*` 标准库包**与 **23 个 `stdx.*` 扩展包**（涵盖文件系统、并发集合、对象池、数据库抽象、`WeakRef`、运行时统计、静态纯 C PCRE2 正则、进程内 `std.unittest`、JSON、纯 C99 摘要/国密 SM4 加密与静态 zlib/tar 压缩）。
- **`wasm32-wasip2`（WASI 0.2 / Component Model）**：直接产出经校验的 WebAssembly 组件（Command 与 Reactor），支持 `--wasm-wit`、`--wasm-world` 与 `--wasm-adapter`；内置 **37 个 `std.*` 标准库包**（含基于 `wasi:sockets` 的 **`std.net`** TCP/UDP 网络套接字）以及 **25 个 `stdx.*` 扩展包**（含 **`stdx.net`** 与基于 `wasi:http/outgoing-handler` 的 **`stdx.net.http`** 客户端）。
- **`wasm32-wasip3`（WASI 0.3 / Component Model Async，`v0.0.8` 新增）**：原生支持 **WASI 0.3 异步组件模型**（默认开启 `--wasm-async`，导出 `wasi:cli/run@0.3.0` 异步入口），运行时将 `Task`、`Future`、监视器等待、定时器以及 `stream<u8>` / `future<u32>` 传输统一挂起在 Component Model `waitable-set` 上实现协作式异步重叠执行；内置 **37 个 `std.*` 标准库包**（`std.net` 直连 **`wasi:sockets@0.3.0`** TCP / UDP / 域名解析）与 **25 个 `stdx.*` 扩展包**（`stdx.net.http` 直连 **`wasi:http@0.3.0`** 客户端），驱动直接完成 WASI 0.3 组件编码与 `wasm-tools` 校验。
- **`wasm32-js`（浏览器 / Node.js）**：通过原生 `cj.*` 宿主 ABI 调用 JavaScript，内置 **35 个 `std.*` 标准库包**（含无文件系统依赖的纯内存进程内 **`std.unittest`**）与 **20 个 `stdx.*` 扩展包**；支持 `@JS[global / property / getter / setter]` 全局与属性互操作、浏览器 `WebAssembly.compileStreaming` 流式加载、`--wasm-jspi`、`--wasm-wide-arithmetic`、`--wasm-fp16`、`--wasm-tail-call`、`--wasm-relaxed-simd` 以及编译器全自动跨调用链克隆的多栈并发 JSPI（`--experimental --wasm-stack-switching`）；并单独分发 **`cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz`** 浏览器内编译器 SDK。

---

## 获取 Wasm32 工具链

### 1. 通过 `cjv` 安装 Wasm32 目标（推荐）

如已安装版本管理器 [`cjv`](https://github.com/Zxilly/cjv)（参见 [安装与环境配置](../first_understanding/install.md)），可直接一条命令为 `cjcj` 通道添加 `wasm` 交叉编译目标（如需 `stdx` 可一并附加 `-c stdx`）：

```bash
cjv install cjcj -t wasm
```

### 2. 手动下载 `-wasm` 整合 SDK（备选）

也可从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 手动下载对应宿主平台的 `-wasm` 整合包。自 `v0.0.8` 起，三个发行目标（`linux-x64-wasm`、`darwin-arm64-wasm`、`win32-x64-wasm`）统一打包完整宿主 SDK 以及全部四个 Wasm 目标（**`wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3`、`wasm32-js`**）的预编译标准库与运行时、`wasm-ld`、`wasi-sysroot`（含 Preview 1 与 Preview 2/3 组件适配器及网络绑定）、宿主端 `tools/wasm/wasm-tools`（及 `tools/wasm/p3/wasm-tools` P3 校验器）和内置 WASI 运行脚本 `tools/wasm/run_wasi.mjs`，无需额外下载独立 P2/P3 工具链：

- Linux x64（`linux-x64-wasm`）：`cjcj-0.0.10-linux-x64-wasm.tar.gz`
- macOS Apple Silicon（`darwin-arm64-wasm`）：`cjcj-0.0.10-darwin-arm64-wasm.tar.gz`
- Windows x64（`win32-x64-wasm`）：`cjcj-0.0.10-windows-x64-wasm.zip`

解压并激活 `envsetup` 即可开始编译四个 Wasm 目标（安装方法见 [安装与环境配置](../first_understanding/install.md)，其他目标的交叉编译包见 [交叉编译](./cross_compilation.md)）。

- **自定义 WASI SDK 兼容性**：通过 `--sysroot` 指向独立 WASI SDK 时，`cjc` 驱动在 `wasm32-wasi` 下会自动检索 `lib/wasm32-wasip1{,-threads}` 与传统的 `lib/wasm32-wasi`，在 `wasm32-wasip2` 下检索 `lib/wasm32-wasip2`，在 `wasm32-wasip3` 下优先检索 `lib/wasm32-wasip3`（当 WASI SDK 尚未提供独立 `wasm32-wasip3/libc.a` 时自动回退复用 `wasm32-wasip2` sysroot 库目录）。
- **内置组件编码器与源码自建**：`-wasm` 整合包已在 `$CANGJIE_HOME/tools/wasm/` 下内置对应宿主平台的 [`wasm-tools`](https://github.com/bytecodealliance/wasm-tools)（驱动依次从 `-B`、`$CANGJIE_HOME/tools/wasm` 与 `PATH` 查找），开箱即可编译 `--target=wasm32-wasip2` 与 `--target=wasm32-wasip3`。若需从 `cjcj` 源码本地自建，仍可通过 `node build/setup.mjs cross-sdk --kind wasip2` 准备固定版本 sysroot 与工具。

### 3. 下载独立 Wasm32 `stdx` 扩展库与浏览器编译器 SDK（可选）

如需在 Wasm32 项目中使用 `stdx.encoding.json`、`stdx.net.http`（`wasm32-wasip2` / `wasm32-wasip3`）、`stdx.crypto.*`、`stdx.compress.zlib`、`stdx.effect` 等扩展库，可额外下载平台无关的独立扩展包：

- `cjcj-stdx-0.0.10-wasm.zip`（附带 `.sha256` 校验文件，具体链接方式见下文 [使用独立 Wasm32 `stdx` 扩展库](#使用独立-wasm32-stdx-扩展库)）

如需在浏览器前端或在线 Playground 中直接编译并执行仓颉代码，可下载独立的浏览器端编译器 SDK 归档：

- `cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz`（附带 `.sha256` 校验文件，详见下文 [浏览器端 Wasm 编译器 SDK](#浏览器端-wasm-编译器-sdkwasm32-js-browser-compiler-sdk)）

---

## 编译与运行第一个 Wasm32 程序

### 1. 编译并运行 `wasm32-wasi` 模块

```cangjie
// hello.cj
main() {
    println("Hello, wasm32-wasi!")
}
```

使用 `--target=wasm32-wasi` 编译：

```bash
cjc --target=wasm32-wasi -O2 hello.cj -o hello.wasm
```

> **提示**：对于体积敏感的 Web / 边缘部署，可以改用 `-Oz` 优化级别以显著减小 `.wasm` 产物体积（参见 [LLVM 23 后端与编译优化](./llvm23_opt.md)）。

方式一：使用 SDK 内置的 Node.js WASI 运行器（要求 Node.js `>= 20`）：

```bash
node "$CANGJIE_HOME/tools/wasm/run_wasi.mjs" hello.wasm
```

方式二：使用独立 WASI 运行时（如 [Wasmtime](https://wasmtime.dev/)）：

```bash
wasmtime hello.wasm
```

若程序需要读取环境变量或访问宿主目录，可按宿主运行时规则透传参数（例如 Wasmtime 使用 `--env KEY=VAL --dir=.`）。

### 2. 编译并运行 `wasm32-js` 模块与进程内单元测试

自 `v0.0.10` 起，`wasm32-js` 由 JavaScript 直接驱动，宿主接入方式与 Go 的 `wasm_exec.js` 和 Emscripten 生成的 JavaScript 脚本类似。编译器生成的 `.mjs` 通过原生 `cj.*` 宿主 ABI 提供标准输入输出、时钟、随机数和进程参数等服务。生成的 Wasm 模块有 **0 个 `wasi_snapshot_preview1` 导入**，无需 WASI 适配层。

`wasm32-wasi`、`wasm32-wasip2` 和 `wasm32-wasip3` 仍使用标准 WASI 接口。部署时为 JS 目标配套更新 `.wasm` 和 `.mjs`，为 WASI 目标选择对应版本的 WASI 宿主。

```cangjie
// hello_js.cj
main() {
    println("Hello, wasm32-js!")
}
```

使用 `--target=wasm32-js` 编译：

```bash
cjc --target=wasm32-js -O2 hello_js.cj -o hello_js.wasm
```

编译完成后会同时产出 `hello_js.wasm`、支持浏览器 `WebAssembly.compileStreaming` 且兼容 Vite / Webpack 的 ES Module 适配脚本 `hello_js.mjs` 以及 TypeScript 类型声明 `hello_js.d.mts`，可直接在 Node.js 中运行或由浏览器 / 打包工具导入：

```bash
node hello_js.mjs
```

可用 Node.js 检查模块的实际导入项：

```bash
node --input-type=module <<'JS'
import { readFile } from "node:fs/promises";
const mod = await WebAssembly.compile(await readFile("hello_js.wasm"));
const imports = WebAssembly.Module.imports(mod);
console.log(imports.filter(i => i.module === "cj").map(i => i.name));
console.log(imports.filter(i => i.module === "wasi_snapshot_preview1").length); // 0
JS
```

自 `v0.0.7` 起，`wasm32-js` 还内置了完全不依赖文件系统的纯内存进程内 `std.unittest` 运行器，可直接使用 `--test` 编译并执行 `@Test` 测试套件与 `@Bench` 基准测试（文件报告输出选项与多 Worker 进程选项会在配置阶段被显式拒绝）：

```bash
cjc --target=wasm32-js --test -O2 math_test.cj -o math_test.wasm
node math_test.mjs
```

若需要在仓颉与 JavaScript 之间双向导入/导出函数、全局对象（`@JS[global]`）、属性访问器（`@JS[property / getter / setter]`）、类、结构体与异步接口（`@JS` / `@JSExport`），以及了解 `.mjs` 适配器 API 与静态库资源合并机制，请参见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)。

### 3. 编译并运行 `wasm32-wasip2` 组件（WASI 0.2 / Component Model）

`wasm32-wasip2` 目标遵循 **WASI 0.2（Preview 2）** 与 **WebAssembly Component Model** 规范，采用标准 WebAssembly 原生异常处理（`try_table`），最终输出产物（Command 可执行文件或 `--output-type=dylib` Reactor 动态组件）均为经过 `wasm-tools` 编码与合法性校验的 `.wasm` 组件：

```cangjie
// hello_p2.cj
main() {
    println("Hello, WASI 0.2 Component!")
}
```

编译并用 `wasm-tools` 查看组件 WIT 接口，随后在开启异常处理的 Wasmtime（推荐 Wasmtime `>= 39`）中运行：

```bash
cjc --target=wasm32-wasip2 -O2 hello_p2.cj -o hello_p2.wasm
wasm-tools component wit hello_p2.wasm
wasmtime run -W exceptions=y hello_p2.wasm
```

- **嵌入自定义 WIT 接口与 Reactor 组件**：编译 `--output-type=dylib`（Reactor 组件）或需要附加自定义 WIT 接口的可执行组件时，可通过 `--wasm-wit <文件或目录>` 与可选的 `--wasm-world <world名>` 将 WIT 类型元数据嵌入组件，并通过 `--wasm-adapter <adapter.wasm>` 覆盖默认的 Preview 1 适配器（导出接口本身需配合 `wit-bindgen` 生成的 C canonical ABI 桩或对应的 `foreign` 声明实现）：

```bash
cjc --target=wasm32-wasip2 --output-type=dylib -O2 \
    --wasm-wit ./wit --wasm-world my-service \
    service.cj binding.o -o service.wasm
```

- **开启宿主网络权限（`std.net` 与 `stdx.net.http`）**：驱动按需链接 `libcjcj-network.a`，未引用网络 API 的普通组件不会触发网络操作；当程序使用 `std.net`（`TcpSocket` / `TcpServerSocket` / `UdpSocket`，基于 `wasi:sockets`）或 `stdx.net.http`（基于 `wasi:http/outgoing-handler`）时，在 Wasmtime 中按需授予套接字或 HTTP 权限即可：

```bash
# 运行使用 std.net TCP/UDP 套接字的 WASI 0.2 组件
wasmtime run -W exceptions=y -S inherit-network=y tcp_app.wasm

# 运行使用 stdx.net.http 发起 HTTP/HTTPS 请求的 WASI 0.2 组件
wasmtime run -W exceptions=y -S http=y -S inherit-network=y http_app.wasm
```

### 4. 编译并运行 `wasm32-wasip3` 异步组件（WASI 0.3 / Component Model Async）

`wasm32-wasip3` 目标面向 **WASI 0.3（Preview 3）** 与 **Component Model Async** 规范（默认启用 `--wasm-async`，并激活条件编译变量 `@When[wasm32_wasip3]`）。驱动使用 s33 值类型索引编码直接生成并校验 WASI 0.3 异步组件（Command 模式导出异步 `wasi:cli/run@0.3.0`，同时对支持 WASI 0.3 的 `wasm-tools` 自动执行 `wasm-tools validate` 并在发布前原子替换输出文件），按需直连 **`wasi:sockets@0.3.0`** 与 **`wasi:http@0.3.0`** 导入接口：

```cangjie
// hello_p3.cj
main() {
    let f = spawn {
        sleep(Duration.millisecond * 10)
        return 42
    }
    println("Hello, WASI 0.3 Async Component! result=${f.get()}")
}
```

使用 `--target=wasm32-wasip3` 编译，并在开启异常处理、组件异步与 WASI 0.3 支持的 Wasmtime 中运行：

```bash
cjc --target=wasm32-wasip3 -O2 hello_p3.cj -o hello_p3.wasm
wasmtime run -W exceptions=y -W component-model-async=y -S p3=y hello_p3.wasm
```

当组件使用 `std.net`（基于 `wasi:sockets@0.3.0` 的异步 `waitable-set` TCP/UDP/DNS 套接字，支持截止时间等待与跨线程等待中断）或 `stdx.net.http`（基于 `wasi:http@0.3.0` 的 HTTP/HTTPS 客户端）时，在 Wasmtime 中一并开启网络或 HTTP 权限：

```bash
# 运行使用 std.net (wasi:sockets@0.3.0) 的 WASI 0.3 组件
wasmtime run -W exceptions=y -W component-model-async=y -S p3=y -S inherit-network=y tcp_p3.wasm

# 运行使用 stdx.net.http (wasi:http@0.3.0) 的 WASI 0.3 组件
wasmtime run -W exceptions=y -W component-model-async=y -S p3=y -S http=y -S inherit-network=y http_p3.wasm
```

---

## 浏览器端 Wasm 编译器 SDK（`wasm32-js` Browser Compiler SDK）

自 `v0.0.8` 起，`cjcj` 提供纯 ES Module 架构的**浏览器端编译器 SDK**（发布包 `cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz`，内含 `cjc-browser-sdk.mjs`、`cjc-browser-sdk.d.ts`、`cjc-compiler.{wasm,mjs}`、`llvm-wasm-backend.{wasm,mjs}`、84 个带 SHA-256 清单校验的 `wasm32_js_cjnative` 标准库 `.cjo`/`.a` 资产以及开箱即用的交互式 `playground.html` / `playground.mjs`）。`cjc-browser-sdk.mjs` 零 Node.js 专属模块依赖，可直接用于浏览器 `<script type="module">`、Web Worker、Vite、esbuild 与 Webpack。

`v0.0.10` 的浏览器 SDK 与命令行生成的适配器使用相同的 `cj.*` 接口。连续提交不同源码时，编译器会清理上次编译的源文件和临时 LLVM IR，并在成功或失败后释放编译上下文。

### 1. 双模式 100% 浏览器内编译管线（`fast` 与 `llvm`）

SDK 通过 `backendMode: 'fast' | 'llvm' | 'auto'` 支持两种完全在浏览器 WebAssembly 沙箱内运行的编译管线，无需任何后端编译服务器或宿主机 `cjc` / `opt` / `llc` / `wasm-ld` 进程：

| 模式 | `backendMode` | 编译管线与适用场景 |
|---|---|---|
| **快速单模块模式** | `'fast'` | 仅加载 `cjc-compiler.wasm`，通过内置 `wasmemit` 直接由 CHIR 生成 `.wasm` 字节码（未挂载 `llvmBackend` 时默认使用 `O0` 以免内联未支持内建），适合毫秒级语法验证、轻量教学示例与快速交互反馈。 |
| **完整 LLVM 23 模式** | `'llvm'` | `cjc-compiler.wasm` 通过文本 IR 后端（`lltext`）产出 LLVM 23 IR，随后交由 Emscripten 编译的 `llvm-wasm-backend.wasm` 在浏览器内存中执行 **LLVM 23 优化（`-O0`/`-O1`/`-O2`/`-O3`/`-Os`/`-Oz`）+ 全部 46 个仓颉专用 Pass + 内存 `wasm-ld`（`lld::wasm::link`）静态归档链接**，完整支持全部 35 个 `wasm32-js` `std.*` 标准库包（如 `std.collection.HashMap`、`std.sort`）、纯仓颉 `rt_wasm` 运行时以及 `@JS` / `@JSExport` 互操作。 |
| **自动选择** | `'auto'`（默认） | 配置了 `llvmBackend` / `llvmBackendUrl` 时优先使用完整 LLVM 23 管线，否则自动使用 `fast` 单模块管线。 |

### 2. 引擎特性探测与全量 `wasm32-js` 编译开关

SDK 内置 `detectFeatures()`、`checkFlagSupport()` 与 `resolveFlags()`，通过 `WebAssembly.validate()` 探测当前浏览器或 Node.js 引擎支持的指令集与宿主提案，并在 `flags: 'all'` 时按宿主能力启用全部 7 项 `wasm32-js` 编译特性（其中 `threads` 仅在 `SharedArrayBuffer` 可用且 `crossOriginIsolated === true` 时自动开启）：

| SDK `FlagKey` | 对应 `cjc` 编译选项 | 引擎能力探测项 |
|---|---|---|
| `'jspi'` | `--wasm-jspi` | `WebAssembly.Suspending` 与 `WebAssembly.promising` |
| `'stackSwitching'` | `--experimental --wasm-stack-switching` | 隐含 `'jspi'`，启用每纤程独立 1 MiB 线性栈与跨调用链自动克隆 |
| `'wideArithmetic'` | `--wasm-wide-arithmetic` | WebAssembly Wide Arithmetic（`+wide-arithmetic`）指令探测 |
| `'fp16'` | `--wasm-fp16` | WebAssembly Half-Precision SIMD（`+fp16`）指令探测 |
| `'tailCall'` | `--wasm-tail-call` | WebAssembly Tail Call（`+tail-call`）指令探测 |
| `'relaxedSimd'` | `--wasm-relaxed-simd` | WebAssembly Relaxed SIMD（`+relaxed-simd`）指令探测 |
| `'threads'` | `--wasm-threads` | 原子指令、`SharedArrayBuffer`、`Worker` 与 `crossOriginIsolated` |

### 3. `cjc-browser-sdk.mjs` API 用法与本地 `playground.html`

所有 `.wasm` 资源在以 `Content-Type: application/wasm` 提供 HTTP 服务时均优先通过 `WebAssembly.compileStreaming` 流式编译（不支持时自动单次请求回退至 `arrayBuffer()`）。`VirtualFileSystem` 与 `loadAssetManifest()` 负责挂载并校验预编译 `.cjo`/`.a` 资产与多文件工程，`compileAndRun()` 支持直接运行 `main()` 可执行程序或调用 `@JSExport` 导出函数/类，并可通过 `worker: true` 与 `timeoutMs` 在独立 Web Worker 中执行带超时隔离的沙箱运行：

```javascript
import { createCjcBrowserCompiler } from "./cjc-browser-sdk.mjs";

const compiler = await createCjcBrowserCompiler({
    wasmUrl: "./cjc-compiler.wasm",
    glueUrl: "./cjc-compiler.mjs",
    llvmBackendUrl: "./llvm-wasm-backend.mjs",
    llvmWasmUrl: "./llvm-wasm-backend.wasm",
    stdlibManifestUrl: "./stdlib-manifest.json",
    stdlibArchivesManifestUrl: "./stdlib-archives-manifest.json",
    backendMode: "llvm",
    flags: "all",
});

// 1) 编译并执行使用 std.collection.HashMap 与 std.sort 的完整标准库程序（LLVM 23 -O2）
const exeRes = await compiler.compileAndRun(
    `
    import std.collection.*
    import std.sort.*

    main() {
        let m = HashMap<String, Int64>([("b", 42), ("a", 17), ("c", 5)])
        let vals = Array<Int64>([m["b"], m["a"], m["c"]])
        sort(vals)
        println("sorted=\${vals[0]},\${vals[1]},\${vals[2]}")
    }
    `,
    { backendMode: "llvm", optLevel: "O2", worker: true, timeoutMs: 10000 }
);
console.log(exeRes.stdout); // "sorted=5,17,42\n"

// 2) 使用 fast 模式快速编译并测试单模块代码
const fastRes = await compiler.compileAndRun(
    `main() { println("fast-mode ok!") }`,
    { backendMode: "fast" }
);
console.log(fastRes.stdout, fastRes.stats.wasmSize);
```

解压 `cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz` 后，可在本地通过任意支持 `application/wasm` MIME 类型的静态 HTTP 服务器直接打开内置的交互式演练场 `playground.html`：

```bash
tar -xzf cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz
python3 -m http.server -d cjcj-v0.0.10-wasm32-js-browser-sdk 8080
# 浏览器访问 http://127.0.0.1:8080/playground.html
```

---

## Wasm32 编译选项与执行模型

### 目标 Triple 与特性选项

| 选项 | 说明 |
|---|---|
| `--target=wasm32-wasi` | 标准 WASI Preview 1 目标（同时支持 `wasm32-wasip1`、`wasm32-unknown-wasi`、`wasm32-unknown-wasip1`），产出独立核心 Wasm 模块，内置 36 个 `std.*` 包（含 `std.fs` 与 `std.unittest`）。 |
| `--target=wasm32-wasip2` | WASI 0.2 / Component Model 目标（同时支持 `wasm32-unknown-wasip2`），激活 `@When[wasm32_wasip2]`（同时保留 `@When[wasm32_wasi]` 与 `@When[wasm]` 为真），产出经 `wasm-tools` 编码与校验的 Command 或 Reactor 组件，内置 **37 个 `std.*` 包**（含 `std.net`）并支持 **25 个 `stdx.*` 包**（含 `stdx.net` 与 `stdx.net.http`）。不支持 `--wasm-threads`。 |
| `--target=wasm32-wasip3` | WASI 0.3 / Component Model Async 目标（同时支持 `wasm32-unknown-wasip3`），默认开启 `--wasm-async` 并激活 `@When[wasm32_wasip3]`（同时保留 `@When[wasm32_wasi]` 与 `@When[wasm]` 为真），产出导出 `wasi:cli/run@0.3.0` 的 WASI 0.3 异步组件或 Reactor 组件，直连 `wasi:sockets@0.3.0` 与 `wasi:http@0.3.0`，内置 **37 个 `std.*` 包**与 **25 个 `stdx.*` 包**。不支持 `--wasm-threads`。 |
| `--target=wasm32-js` | 面向浏览器 / JS 宿主的目标（同时支持 `wasm32-unknown-js`），激活 `@JS` / `@JSExport` 互操作注解（参见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)），内置 **35 个 `std.*` 包**（含无文件系统依赖的 `std.unittest`）并自动生成流式加载 `.mjs` 适配脚本与 `.d.mts` 类型声明；随全部三个 `*-wasm` SDK 一同分发。 |
| `--wasm-async` | 仅适用于 `wasm32-wasip3` 目标（且在该目标下默认开启；其他目标传入会报错），启用 Component Model 原生异步提升/降级与 `waitable-set` 运行时调度。 |
| `--wasm-threads` | 适用于 `wasm32-wasi` 与 `wasm32-js` 目标（`wasm32-wasip2` 与 `wasm32-wasip3` 不支持），启用 WebAssembly Threads（原子指令与共享线性内存）并链接多线程 Wasm 运行时。 |
| `--wasm-tail-call` | 仅适用于 Wasm 目标，启用 WebAssembly Tail Call（`+tail-call`）扩展指令。 |
| `--wasm-relaxed-simd` | 仅适用于 Wasm 目标，启用 WebAssembly Relaxed SIMD（`+relaxed-simd`）扩展指令。 |
| `--wasm-wide-arithmetic` | 仅适用于 Wasm 目标，启用 WebAssembly Wide Arithmetic（`+wide-arithmetic`）宽整数算术扩展指令。 |
| `--wasm-fp16` | 仅适用于 Wasm 目标，启用 WebAssembly Half-Precision SIMD（`+fp16`）半精度向量扩展指令。 |
| `--wasm-jspi` | 仅适用于 Wasm 目标，在 `wasm32-js` 生成的 `.mjs` 适配器中显式启用原生 WebAssembly JSPI 契约（包装异步初始化/入口，并在浏览器主线程上启用非阻塞 Worker `join`）。 |
| `--wasm-stack-switching` | 实验性 Wasm 目标选项（必须配合 `--experimental` 使用，隐含启用 JSPI 并激活 `@When[wasm_stack_switching]`），启用编译器全自动跨调用链克隆的多栈并发 JSPI 运行时与适配器支持。 |
| `--wasm-wit <path>` | 仅适用于 `wasm32-wasip2` 或 `wasm32-wasip3` 的 `exe` 或 `dylib` 输出，嵌入指定 `.wit` 文件或 WIT 包目录（最终 `-o` 输出路径不得位于该 WIT 目录内部）。 |
| `--wasm-world <name>` | 仅适用于 `wasm32-wasip2` 或 `wasm32-wasip3` 的 `exe` 或 `dylib` 输出（须配合 `--wasm-wit`），指定从 WIT 定义中选取的 `world` 名称。 |
| `--wasm-adapter <file>` | 仅适用于 `wasm32-wasip2` 或 `wasm32-wasip3` 的 `exe` 或 `dylib` 输出，覆盖组件编码时使用的 WASI Preview 1 适配器 `.wasm` 文件。 |
| `--wasm-js-asset <file>` | 仅适用于 `wasm32-js` 目标，声明需随输出一同携带的 JS 模块或静态资源文件（可重复指定，收集至 `<stem>.providers/`）。 |

### 运行时执行模式：JavaScript、WASI P1/P2/P3、Reactor、Threads 与多栈并发 JSPI

`cjcj-runtime` 的 `rt_wasm` 包支持以下执行模式：

1. **JavaScript 宿主模式**：浏览器或 Node.js 加载 `.mjs`，由适配器提供 `cj.*` 导入并启动模块，详见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)。
2. **WASI Preview 1 Command 模式**：常规 `_start` 入口，启动期完成静态根注册、静态泛型 `TypeInfo` 初始化并启用 GC，执行 `main()` 后退出。
3. **WASI 0.2（Preview 2）Component 模式**：驱动先通过 `wasm-ld` 链接采用标准 Wasm `try_table` 异常处理的核心模块与按需提取的 `libcjcj-network.a`，随后自动串联 `wasm-tools component embed`（当指定 `--wasm-wit` 时）、`wasm-tools component new --adapt wasi_snapshot_preview1=<adapter>` 与 `wasm-tools validate`（对 Command 组件还会校验导出 `wasi:cli/run`），全部校验通过后才以原子方式发布目标 `.wasm` 组件文件。
4. **WASI 0.3（Preview 3）Async Component 模式**：运行时将 `Task`、`Future`、监视器等待、休眠以及 `stream<u8>` / `future<u32>` 通道读写统一挂起在 Component Model `waitable-set` 上，使同一组件内多个兄弟任务的定时器、流传输与 `wasi:sockets@0.3.0` / `wasi:http@0.3.0` 网络等待能够并发重叠推进（支持带截止时间的等待与跨线程唤醒中断；受限于核心 Wasm 尚无引擎级组件栈切换，嵌套挂起的纤程按 LIFO 顺序恢复，运行时会自动诊断非 LIFO 唤醒或无就绪任务的本地死锁，同时驱动拒绝超过 16 个扁平参数的异步 WIT 导出）。
5. **Reactor 库模式（`CjWasmReactor`）**：适用于被宿主多次按需调用导出函数的无 `_start` 长生命周期模块（含 `wasm32-wasip2` / `wasm32-wasip3` `--output-type=dylib` Reactor 组件与 `wasm32-js --output-type=dylib` 模块），在入口处校验活跃纤程归属与未包装重入边界。
6. **WASI / JS Threads 模式（`CjWasmThreads`）**：启用 `--wasm-threads` 后通过 `_Thread_local` 维护每线程阴影根栈与堆锁同步，并支持锁保护的多线程终结器队列排空；在 `wasm32-js` 下使用带完成标签校验的 Worker 线程池，配合 `--wasm-jspi` 时可在浏览器主线程以非阻塞 `WebAssembly.Suspending` 方式等待 Worker 结束。
7. **JSPI 异步挂起与编译器全自动多栈并发隔离（`CjWasmJspi`）**：
   - **默认单栈非重叠守卫**：默认情况下通过 `cjw_jspi_call` 在异步宿主 import 前后保存并恢复当前线程的阴影根栈（`__cj_root_top`）与飞行中异常状态，并显式拦截同一线程上的重叠挂起以防覆盖共享的线性内存 `__stack_pointer`。
   - **实验性多栈并发 JSPI（`--experimental --wasm-stack-switching`）**：每次可挂起导出调用通过无栈帧（frameless）入口桩进入 `cjw_jspi_entry`，在托管堆外分配独立的 16 字节对齐 **1 MiB 向下增长线性栈**（栈底带 4 KiB 哨兵保护区并执行栈边界检查），参数与返回值通过每次调用独立的堆块传递并在正常返回或异常展开时自动释放；自 `v0.0.8` 起，编译器自动沿可挂起导出到可挂起导入之间的调用链（含跨包调用与间接调用）克隆携带纤程 owner 参数的函数变体以调用 `cjw_jspi_fiber_call`，并对所有普通导出统一接入重入与归属守卫。挂起期间纤程的独立阴影根链、TLAB、线程 ID 与异常对象保留在 `cjw_trace_contexts` 中供 GC 精确枚举，同时按 Worker 维护 `CJ_MCC_ExclusiveScope` 嵌套深度，安全支撑多个异步 JSPI 导出并发交错挂起与宿主重入。

---

## Wasm32 垃圾回收、自举纯仓颉堆与运行时改进

不同于原生平台的 [分代并发 ZGC](../concurrency/zgc_runtime.md)，Wasm32 平台采用专为线性内存设计的**非移动精确标记-清除（Non-Moving Mark-Sweep）回收器**，并在 `v0.0.8` 中将单线程目标的默认堆实现全面切换为纯仓颉编写的自举包 **`rt_wasm`**：

- **默认启用纯仓颉自举堆 `rt_wasm`（`CJW_SELFHOST_HEAP=ON`）**：自 `v0.0.8` 起，`wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3` 与 `wasm32-js` 全部四个单线程 Wasm32 目标默认开启 `CJW_SELFHOST_HEAP=ON`，由 `cjc --freestanding -O2` 直接将纯仓颉 `rt_wasm` 包编译进 `libcangjie-runtime.a`，原生定义 `CJ_MCC_New*`、`CJ_MCC_OnFinalizerCreated`、`cjw_collect`、`cjw_arena_bytes` 与 `cjw_tlab_return` 等分配与回收入口，完整对齐 `CJ_WASM_GOGC`、`cjw_gc_set_hook` 周期回调、`CJ_WASM_GC_VERIFY` 退出堆校验与 `CJ_WASM_HEAP_REDZONE` 16 字节尾红区检查（源码构建时可通过 `-DCJW_SELFHOST_HEAP=OFF` 显式切回 C 堆对照臂；开启 `--wasm-threads` / `CJW_THREADS=ON` 时自动使用多线程 C 堆实现）。
- **静态体积与阴影根栈帧压缩（`v0.0.8`）**：运行时静态 BSS 与代码段瘦身配合编译器将同一函数的阴影根栈区间合并为单个 `alloca` 并跳过无变化根槽写入，使 `v0.0.8` 生成的 `.wasm` 二进制体积相对 `v0.0.7` 缩减 **`16.7%`**（约 `1.00 MB` vs `1.20 MB`），初始线性内存页数由 `27` 页（`1,728 KiB`）降至 **`19` 页（`1,216 KiB`，`-29.6%`）**；启用纯仓颉 `rt_wasm` 堆相对 C 堆仅增加 **`+3.5 KiB`（`+0.35%`）** 二进制体积。
- **线性内存堆布局与快速分配**：按 Wasm 页通过 `memory.grow` 按需扩展，内部划分为 4 KiB 块、分档小对象 size class、大对象连续块区间以及 8 字节粒度旁路位图；内置块内位图游标、4 级空闲区间索引、TLAB 批量分配与双位图交换（Double-Bitmap Swap）。
- **精确根发现与 `TypeInfo` 闭环**：编译器最后一个 IR Pass 自动插入**阴影根栈（Shadow Root Frame, `CjwRootFrame`）**，结合静态根表与运行时内部根槽位枚举根集合，并在启动期初始化静态泛型 `TypeInfo` 及元组、函数类型、接口默认方法与泛型外层 `TypeInfo` 的运行时类型查询。
- **Post-STW `~init()` 终结器、ZGC 对齐 `WeakRef` 与 OOM 兜底回收**：GC 标记阶段先判定对象存活状态并清理已失效的 `WeakRef` 弱引用，随后在 STW 结束后安全执行带锁保护的对象 `~init()` 终结器排空；线性内存无法继续扩容或慢路径分配失败前，运行时强制执行一次兜底全堆回收（Last-Ditch GC），确认无法腾出空间后才报告 OOM。
- **Wasm32 8 字节对象头与 SIMD128 加速**：所有仓颉 LLVM 优化 Pass 均严格遵循 Wasm32 的 8 字节对象头布局；运行时休眠与熵源采用标准 POSIX `clock_nanosleep` 与 `getentropy`，字符串高频操作启用 Wasm SIMD128 向量化加速。

### Wasm32 GC 环境变量

在 WASI 宿主中传递以下环境变量即可实时调优或诊断 Wasm32 GC 行为：

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `CJ_WASM_GOGC` | `100` | GC 触发节奏百分比（类 Go `GOGC`）：在上一次 GC 存活字节数基础上新分配达到 `CJ_WASM_GOGC%` 时触发下次 GC（下限阈值 `8 MiB`）。设为 `off` 可关闭按比例自动触发（耗尽空闲块时仍会触发兜底回收）。调大（如 `200`）可减少 GC 次数换取吞吐，调小（如 `50`）可压低线性内存峰值。 |
| `CJ_WASM_GC_STATS` | 关闭 | 设为 `1` 时在进程退出或回收阶段打印 Wasm 堆与 GC 统计信息（堆字节数、存活字节数、累计分配/释放量、回收次数等）。 |
| `CJ_WASM_GC_VERIFY` | 关闭 | 设为 `1` 在退出时执行全堆元数据一致性校验并输出一行摘要至 `stderr`；设为 `2` 额外列出所有无法追踪的 `TypeInfo` 名称。校验失败以退出码 `139` 终止。 |
| `CJ_WASM_GC_EVERY` | 关闭 | 设为 `1` 时在**每次**托管分配都强制执行一次完整 GC（用于测试阴影根栈覆盖度）。 |
| `CJ_WASM_GC_POISON` | 关闭 | 设为 `1` 时对已回收对象槽位写入特定哨兵字节模式，辅助定位生命周期问题。 |
| `CJ_WASM_HEAP_REDZONE` | 关闭 | 设为 `1` 时为每次分配附加 16 字节红区保护并启用回收槽位填充。 |
| `CJ_WASM_TRAP_ON_UNSUPPORTED` | 关闭 | 设为 `1` 时在触及未支持特性处立即触发 Wasm `unreachable` trap，而非以错误码 `135` 退出。 |

示例（以 Wasmtime 调优并查看 GC 统计）：

```bash
wasmtime --env CJ_WASM_GOGC=200 --env CJ_WASM_GC_STATS=1 hello.wasm
```

---

## 标准库支持矩阵（`v0.0.10`）

下表列出 `v0.0.10` 的支持范围。当前标准库的 Wasm 包清单见 [cjcj-std 的 `libs/cmake/WasmStdPackages.cmake`](https://github.com/cjcj-dev/cjcj-std/blob/master/libs/cmake/WasmStdPackages.cmake)。

- **`wasm32-wasip2` 与 `wasm32-wasip3`**：均内置 **37 个 `std.*` 包**（在 `wasm32-wasi` 全部 36 个包基础上分别提供基于 WASI 0.2 `wasi:sockets` 与 WASI 0.3 `wasi:sockets@0.3.0` 的 **`std.net`**）。
- **`wasm32-wasi`**：共内置 **36 个 `std.*` 包**（35 个通用包 + WASI 文件系统 `std.fs`）。
- **`wasm32-js`**：共内置 **35 个 `std.*` 包**（含无文件系统依赖的进程内 **`std.unittest`** 运行器，仅不含 `std.fs` 与 `std.net`）。

| 分类 | 标准库包 | `wasm32-wasi` | `wasm32-wasip2` | `wasm32-wasip3` | `wasm32-js` | 说明 |
|---|---|---|---|---|---|---|
| **核心与语言基础** | `std`、`std.core`、`std.overflow`、`std.convert`、`std.unicode` | ✅ | ✅ | ✅ | ✅ | 完整支持语言核心类型、异常（Wasm EH）与 Wasm SIMD128 加速字符串处理 |
| **数据结构与算法** | `std.collection`、`std.collection.concurrent`、`std.sort`、`std.binary`、`std.math`、`std.math.numeric`、`std.random` | ✅ | ✅ | ✅ | ✅ | 纯计算集合、并发集合与跨包内联大小端读写均可用 |
| **I/O、环境与时间** | `std.console`、`std.io`、`std.env`、`std.argopt`、`std.time` | ✅ | ✅ | ✅ | ✅ | 基于 WASI Preview 1/2/3 或 JS 宿主适配与标准 POSIX `clock_nanosleep` 实现 |
| **文件系统** | `std.fs` | ✅ | ✅ | ✅ | ❌ | 依赖 WASI 宿主预打开目录（preopened dirs） |
| **网络套接字** | `std.net` | ❌ | ✅ | ✅ | ❌ | `wasip2` 基于 WASI 0.2 `wasi:sockets`；`wasip3` 直连 WASI 0.3 `wasi:sockets@0.3.0` 并接入 `waitable-set` 异步等待 |
| **正则与文本匹配** | `std.regex` | ✅ | ✅ | ✅ | ✅ | 静态交叉编译纯 C **PCRE2**，无需外部动态库 |
| **引用、对象池与运行时** | `std.ref`、`std.objectpool`、`std.runtime` | ✅ | ✅ | ✅ | ✅ | `std.ref` 支持 ZGC 对齐的真实 `WeakRef` 清理；`std.runtime` 返回真实 Wasm GC / 堆 / 线程统计 |
| **并发与同步** | `std.sync`、`std.concurrent`、`std.interop` | ✅ | ✅ | ✅ | ✅ | 支持同步原语、`Timer` 等高层并发工具（`wasip3` 下挂起于 `waitable-set`）与互操作基础类型 |
| **数据库抽象接口** | `std.database`、`std.database.sql` | ✅ | ✅ | ✅ | ✅ | 通用 SQL 接口与驱动注册抽象可用 |
| **基础密码学** | `std.crypto`、`std.crypto.cipher`、`std.crypto.digest` | ✅ | ✅ | ✅ | ✅ | 基础加解密与摘要接口（配合 `stdx.crypto.*` 可使用完整算法实现） |
| **单元测试支撑与进程内运行器** | `std.unittest`、`std.unittest.{common,diff,mock,mock.internal,prop_test}` | ✅ | ✅ | ✅ | ✅ | 宏展开在宿主端执行，四个 Wasm 目标均支持以 `--test` 直接在进程内执行 `@Test` 测试套件（`wasm32-js` 采用纯内存无文件系统实现） |
| **进程与动态反射** | `std.process`、`std.posix`、`std.reflect` | ❌ | ❌ | ❌ | ❌ | WebAssembly 沙箱不支持宿主子进程派生、完整 POSIX 进程控制、动态库加载与动态反射 |

> **当前 Wasm32 运行时已知边界**
>
> - Wasm32 不支持 [Local Mode](../local_mode/local_mode.md) 的局部区域分配。启用 `--enable-local-mode` 时，若同时指定 `--cfg "local_mode_api=on"`，编译器在检查选项时即报错。否则，只有在生成代码时需要局部区域支持才会报错。
> - `wasm32-wasip2` 与 `wasm32-wasip3` 组件不支持 `--wasm-threads`；`wasm32-wasip3` 核心 Wasm 纤程在 `waitable-set` 上嵌套挂起时遵循 LIFO 恢复顺序。
> - Wasm32 GC 为非移动、非分代、单周期同步 Mark-Sweep；线性内存按 WebAssembly 规范只增不减（回收空间留在堆内部空闲表复用，不归还宿主）。
> - 不支持动态库运行时加载（`LoadCJLibrary`）与 `std.reflect` 动态元数据反射；`WeakRef` 弱引用清理与 post-STW `~init()` 终结器已完整可用。

---

## 使用独立 Wasm32 `stdx` 扩展库

每次发布均附带一份平台无关的独立扩展库归档 **`cjcj-stdx-<version>-wasm.zip`**（面向四大 Wasm 目标生成静态 `.cjo` 与 `.a` 产物）：

- `wasm32_wasip3_cjnative/static/stdx/`：**25 个 `stdx.*` 包**（`v0.0.8` 新增，含直连 `wasi:http@0.3.0` 的 `stdx.net` 与 `stdx.net.http`）
- `wasm32_wasip2_cjnative/static/stdx/`：**25 个 `stdx.*` 包**（含基于 WASI 0.2 `wasi:http/outgoing-handler` 的 `stdx.net` 与 `stdx.net.http`）
- `wasm32_wasi_cjnative/static/stdx/`：**23 个 `stdx.*` 包**
- `wasm32_js_cjnative/static/stdx/`：**20 个 `stdx.*` 包**

### Wasm32 `stdx` 包支持清单

| 分类 | `stdx` 包 | `wasm32-wasi` | `wasm32-wasip2` | `wasm32-wasip3` | `wasm32-js` | 说明 |
|---|---|---|---|---|---|---|
| **顶层与编解码** | `stdx`、`stdx.encoding`、`stdx.encoding.base64`、`stdx.encoding.hex`、`stdx.encoding.url`、`stdx.encoding.json`、`stdx.encoding.json.stream` | ✅ | ✅ | ✅ | ✅ | 完整支持 Base64 / Hex / URL 与流式/DOM JSON 解析序列化 |
| **序列化** | `stdx.serialization`、`stdx.serialization.serialization` | ✅ | ✅ | ✅ | ✅ | 通用 `Serializable` / `DataModel` 序列化框架 |
| **日志与字符串驻留** | `stdx.log`、`stdx.logger`、`stdx.string_intern` | ✅ | ✅ | ✅ | ✅ | 结构化日志与字符串池缓存 |
| **纯 C99 密码学** | `stdx.crypto`、`stdx.crypto.common`、`stdx.crypto.digest`、`stdx.crypto.crypto` | ✅ | ✅ | ✅ | ✅ | 零 OpenSSL 依赖：`digest` 内置纯 C99 **MD5 / SHA-1 / SHA-224 / SHA-256 / SHA-384 / SHA-512 / SM3 / HMAC**；`crypto` 内置纯 C99 **`SecureRandom`** 与国密 **`SM4`**（ECB / CBC / CTR / OFB / CFB128 / GCM） |
| **Effect 与 Actors** | `stdx.effect`、`stdx.actors` | ✅ | ✅ | ✅ | ✅ | 代数效应处理与 Actor 并发抽象（`stdx.actors.macros` 宏包仍在宿主侧展开） |
| **压缩（zlib）** | `stdx.compress.zlib` | ✅ | ✅ | ✅ | ✅ | 基于内置静态交叉编译 **zlib**，支持 gzip / deflate 压缩解压 |
| **压缩（tar / 顶层）** | `stdx.compress`、`stdx.compress.tar` | ✅ | ✅ | ✅ | ❌ | 依赖 WASI `std.fs` 文件系统读写 |
| **测试扩展** | `stdx.unittest` | ✅ | ✅ | ✅ | ✅ | 扩展测试辅助能力 |
| **测试数据驱动** | `stdx.unittest.data` | ✅ | ✅ | ✅ | ❌ | 依赖 WASI `std.fs` 读取测试数据文件 |
| **HTTP 客户端（WASI 0.2 / 0.3）** | `stdx.net`、`stdx.net.http` | ❌ | ✅ | ✅ | ❌ | `wasip2` 基于 `wasi:http/outgoing-handler`；`wasip3` 基于 `wasi:http@0.3.0` 异步组件客户端（通过 `ClientBuilder().build()` 构建，由宿主托管 TLS 与连接池；不含服务端、WebSocket、代理或自定义 TLS 配置） |
| **TLS / X.509 / 编译器工具** | `stdx.net.tls`、`stdx.crypto.{x509,keys}`、`stdx.fuzz`、`stdx.chir`、`stdx.syntax`、`stdx.dynamicLoader` | ❌ | ❌ | ❌ | ❌ | 依赖原生 OpenSSL、宿主进程控制或动态库加载 |

### 下载并在命令行中链接 Wasm32 `stdx`

1. 下载并解压 `cjcj-stdx-0.0.10-wasm.zip`：

```bash
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.10/cjcj-stdx-0.0.10-wasm.zip
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.10/cjcj-stdx-0.0.10-wasm.zip.sha256
sha256sum -c cjcj-stdx-0.0.10-wasm.zip.sha256

unzip cjcj-stdx-0.0.10-wasm.zip -d "$HOME/.local/cjcj-stdx-wasm"
```

2. 编写使用 `stdx.encoding.json` 的示例程序 `json_demo.cj`：

```cangjie
import stdx.encoding.json.*

main() {
    let value = JsonValue.fromStr("{\"answer\": 42}").asObject()["answer"].asInt().getValue()
    println("stdx.encoding.json answer=${value}")
}
```

3. 使用 `--import-path`、`-L` 与 `-lstdx.*` 编译并运行（需将传递依赖包一并传入 `-l`，例如 `stdx.encoding.json` 依赖 `stdx.serialization.serialization`）：

```bash
# wasm32-wasi 目标
STDX_WASI="$HOME/.local/cjcj-stdx-wasm/wasm32_wasi_cjnative/static/stdx"
cjc --target=wasm32-wasi -O2 \
    --import-path "$STDX_WASI" \
    -L "$STDX_WASI" \
    -lstdx.encoding.json \
    -lstdx.serialization.serialization \
    json_demo.cj -o json_demo.wasm

node "$CANGJIE_HOME/tools/wasm/run_wasi.mjs" json_demo.wasm
```

针对 `wasm32-js` 目标，只需将目录前缀切换为 `wasm32_js_cjnative/static/stdx` 并使用 `--target=wasm32-js`：

```bash
# wasm32-js 目标
STDX_JS="$HOME/.local/cjcj-stdx-wasm/wasm32_js_cjnative/static/stdx"
cjc --target=wasm32-js -O2 \
    --import-path "$STDX_JS" \
    -L "$STDX_JS" \
    -lstdx.encoding.json \
    -lstdx.serialization.serialization \
    json_demo.cj -o json_demo_js.wasm

node json_demo_js.mjs
```

针对 `wasm32-wasip2` 或 `wasm32-wasip3` 目标，将目录前缀切换为 `wasm32_wasip2_cjnative/static/stdx` 或 `wasm32_wasip3_cjnative/static/stdx` 即可使用 `stdx.net.http` 发起由宿主托管 TLS 与连接池的 HTTP/HTTPS 请求：

```bash
# wasm32-wasip2 目标（链接 stdx.net.http 及其传递依赖）
STDX_P2="$HOME/.local/cjcj-stdx-wasm/wasm32_wasip2_cjnative/static/stdx"
cjc --target=wasm32-wasip2 -O2 \
    --import-path "$STDX_P2" \
    -L "$STDX_P2" \
    -lstdx.net.http -lstdx.net -lstdx.encoding.url -lstdx.encoding.base64 \
    -lstdx.log -lstdx.logger -lstdx.compress.zlib -lstdx.crypto.common \
    http_demo.cj -o http_demo.wasm

wasmtime run -W exceptions=y -S http=y -S inherit-network=y http_demo.wasm

# wasm32-wasip3 目标（WASI 0.3 wasi:http@0.3.0 异步组件客户端）
STDX_P3="$HOME/.local/cjcj-stdx-wasm/wasm32_wasip3_cjnative/static/stdx"
cjc --target=wasm32-wasip3 -O2 \
    --import-path "$STDX_P3" \
    -L "$STDX_P3" \
    -lstdx.net.http -lstdx.net -lstdx.encoding.url -lstdx.encoding.base64 \
    -lstdx.log -lstdx.logger -lstdx.compress.zlib -lstdx.crypto.common \
    http_demo.cj -o http_demo_p3.wasm

wasmtime run -W exceptions=y -W component-model-async=y -S p3=y -S http=y -S inherit-network=y http_demo_p3.wasm
```

---

## 后续演进方向

1. **WASI 0.3 服务端 HTTP 世界与引擎级组件栈切换**：扩展面向无服务器网关的 `wasi:http/incoming-handler` 服务端组件支持，并在引擎支持 Component Model Threading / Stack Switching 后解除核心 Wasm 嵌套挂起纤程的 LIFO 恢复限制。
2. **纯仓颉 `rt_wasm` 回收热循环加速**：进一步优化 `rt_wasm` 标记-清除热路径与小对象批量分配开销。
3. **浏览器编译器 SDK 增量编译与 Worker 协作**：利用 `VirtualFileSystem` 变更追踪在浏览器内复用多包 `.cjo` 缓存，缩短连续交互编译延迟。
