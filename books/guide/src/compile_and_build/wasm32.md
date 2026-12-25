# WebAssembly (Wasm32) 开发指南

`cjcj` 内置端到端的 **WebAssembly (`wasm32`)** 编译后端与专用运行时，无需依赖外部 Emscripten 工具链即可直接将仓颉代码编译为独立 `.wasm` 核心模块或 WASI 0.2 组件，并在 WASI 宿主（Wasmtime / Node.js 等）或浏览器 / Node.js JS 环境中运行。

在 **`v0.0.7`** 中，Wasm32 工具链完整覆盖三大目标并进一步打通组件模型、网络栈与异步宿主互操作：

- **`wasm32-wasi`（WASI Preview 1）**：内置 **36 个 `std.*` 标准库包**与 **23 个 `stdx.*` 扩展包**（涵盖文件系统、并发集合、对象池、数据库抽象、`WeakRef`、运行时统计、静态纯 C PCRE2 正则、进程内 `std.unittest`、JSON、纯 C99 摘要/国密 SM4 加密与静态 zlib/tar 压缩）。
- **`wasm32-wasip2`（WASI 0.2 / Component Model，`v0.0.7` 新增）**：直接产出经校验的 WebAssembly 组件（Command 与 Reactor），支持 `--wasm-wit`、`--wasm-world` 与 `--wasm-adapter`；内置 **37 个 `std.*` 标准库包**（新增基于 `wasi:sockets` 的 **`std.net`** TCP/UDP 网络套接字）以及 **25 个 `stdx.*` 扩展包**（新增 **`stdx.net`** 与基于 `wasi:http/outgoing-handler` 的 **`stdx.net.http`** 客户端）。
- **`wasm32-js`（浏览器 / Node.js JS 宿主）**：内置 **35 个 `std.*` 标准库包**（`v0.0.7` 新增无文件系统依赖的纯内存进程内 **`std.unittest`** `@Test` 运行器）与 **20 个 `stdx.*` 扩展包**；完整支持 `@JS[global / property / getter / setter]` 全局与属性互操作、浏览器 `WebAssembly.compileStreaming` 流式加载与打包器安全 `.mjs` 适配器、`--wasm-jspi`、`--wasm-wide-arithmetic`、`--wasm-fp16` 以及实验性多栈并发 JSPI（`--experimental --wasm-stack-switching`）。

---

## 获取 Wasm32 工具链

### 1. 通过 `cjv` 安装 Wasm32 目标（推荐）

如已安装版本管理器 [`cjv`](https://github.com/Zxilly/cjv)（参见 [安装与环境配置](../first_understanding/install.md)），可直接一条命令为 `cjcj` 通道添加 `wasm` 交叉编译目标（如需 `stdx` 可一并附加 `-c stdx`）：

```bash
cjv install cjcj -t wasm
```

### 2. 手动下载 `-wasm` 整合 SDK（备选）

也可从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 手动下载对应宿主平台的 `-wasm` 整合包。三个发行目标（`linux-x64-wasm`、`darwin-arm64-wasm`、`win32-x64-wasm`）均包含完整宿主 SDK、**`wasm32-wasi`（36 个 `std.*` 包）与 `wasm32-js`（35 个 `std.*` 包）双目标预编译标准库及运行时**、`wasm-ld`、`wasi-sysroot` 21.0 以及内置 WASI 运行脚本 `tools/wasm/run_wasi.mjs`：

- Linux x64（`linux-x64-wasm`）：`cjcj-0.0.7-linux-x64-wasm.tar.gz`
- macOS Apple Silicon（`darwin-arm64-wasm`）：`cjcj-0.0.7-darwin-arm64-wasm.tar.gz`
- Windows x64（`win32-x64-wasm`）：`cjcj-0.0.7-windows-x64-wasm.zip`

解压并激活 `envsetup` 即可开始编译（安装方法见 [安装与环境配置](../first_understanding/install.md)，其他目标的交叉编译包见 [交叉编译](./cross_compilation.md)）。

- **自定义 WASI SDK 兼容性**：通过 `--sysroot` 指向独立 WASI SDK 时，`cjc` 驱动在 `wasm32-wasi` 下会自动检索 `lib/wasm32-wasip1{,-threads}` 与传统的 `lib/wasm32-wasi`，在 `wasm32-wasip2` 下则检索 `lib/wasm32-wasip2`。
- **准备 `wasm32-wasip2` 组件工具链叠加层**：`wasm32-wasip2` 使用独立的 `wasm32_wasip2_cjnative` 标准库/运行时目录、WASI SDK 25 sysroot（含 `wasi_snapshot_preview1.{command,reactor}.wasm` 适配器与 `libcjcj-network.a` WIT 绑定归档）以及宿主端的 [`wasm-tools`](https://github.com/bytecodealliance/wasm-tools) 组件编码器（驱动依次从 `-B`、`$CANGJIE_HOME/tools/wasm` 与 `PATH` 查找）。基于 `cjcj` 源码构建或叠加 WASI 0.2 目标层时，可通过 `node build/setup.mjs cross-sdk --kind wasip2` 准备固定版本的 WASI 0.2 sysroot 与工具，再构建 `--cross wasm32-wasip2` 运行时与标准库。

### 3. 下载独立 Wasm32 `stdx` 扩展库（可选）

如需在 Wasm32 项目中使用 `stdx.encoding.json`、`stdx.net.http`（`wasm32-wasip2`）、`stdx.crypto.*`、`stdx.compress.zlib`、`stdx.effect` 等扩展库，可额外下载平台无关的独立扩展包：

- `cjcj-stdx-0.0.7-wasm.zip`（附带 `.sha256` 校验文件）

具体目录结构与命令行链接方式见下文 [使用独立 Wasm32 `stdx` 扩展库](#使用独立-wasm32-stdx-扩展库)。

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

---

## Wasm32 编译选项与执行模型

### 目标 Triple 与特性选项

| 选项 | 说明 |
|---|---|
| `--target=wasm32-wasi` | 标准 WASI Preview 1 目标（同时支持 `wasm32-wasip1`、`wasm32-unknown-wasi`、`wasm32-unknown-wasip1`），产出独立核心 Wasm 模块，内置 36 个 `std.*` 包（含 `std.fs` 与 `std.unittest`）。 |
| `--target=wasm32-wasip2` | WASI 0.2 / Component Model 目标（同时支持 `wasm32-unknown-wasip2`），激活 `@When[wasm32_wasip2]`（同时保留 `@When[wasm32_wasi]` 与 `@When[wasm]` 为真），产出经 `wasm-tools` 编码与校验的 Command 或 Reactor 组件，内置 **37 个 `std.*` 包**（新增 `std.net`）并支持 **25 个 `stdx.*` 包**（新增 `stdx.net` 与 `stdx.net.http`）。不支持 `--wasm-threads`。 |
| `--target=wasm32-js` | 面向浏览器 / JS 宿主的目标（同时支持 `wasm32-unknown-js`），激活 `@JS` / `@JSExport` 互操作注解（参见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)），内置 **35 个 `std.*` 包**（含无文件系统依赖的 `std.unittest`）并自动生成流式加载 `.mjs` 适配脚本与 `.d.mts` 类型声明；随全部三个 `*-wasm` SDK 一同分发。 |
| `--wasm-threads` | 适用于 `wasm32-wasi` 与 `wasm32-js` 目标（`wasm32-wasip2` 不支持），启用 WebAssembly Threads（原子指令与共享线性内存）并链接多线程 Wasm 运行时。 |
| `--wasm-tail-call` | 仅适用于 Wasm 目标，启用 WebAssembly Tail Call（`+tail-call`）扩展指令。 |
| `--wasm-relaxed-simd` | 仅适用于 Wasm 目标，启用 WebAssembly Relaxed SIMD（`+relaxed-simd`）扩展指令。 |
| `--wasm-wide-arithmetic` | 仅适用于 Wasm 目标，启用 WebAssembly Wide Arithmetic（`+wide-arithmetic`）宽整数算术扩展指令。 |
| `--wasm-fp16` | 仅适用于 Wasm 目标，启用 WebAssembly Half-Precision SIMD（`+fp16`）半精度向量扩展指令。 |
| `--wasm-jspi` | 仅适用于 Wasm 目标，在 `wasm32-js` 生成的 `.mjs` 适配器中显式启用原生 WebAssembly JSPI 契约（包装异步初始化/入口，并在浏览器主线程上启用非阻塞 Worker `join`）。 |
| `--wasm-stack-switching` | 实验性 Wasm 目标选项（必须配合 `--experimental` 使用，隐含启用 JSPI 并激活 `@When[wasm_stack_switching]`），启用多栈并发 JSPI 运行时与适配器支持。 |
| `--wasm-wit <path>` | 仅适用于 `wasm32-wasip2` 的 `exe` 或 `dylib` 输出，嵌入指定 `.wit` 文件或 WIT 包目录（最终 `-o` 输出路径不得位于该 WIT 目录内部）。 |
| `--wasm-world <name>` | 仅适用于 `wasm32-wasip2` 的 `exe` 或 `dylib` 输出（须配合 `--wasm-wit`），指定从 WIT 定义中选取的 `world` 名称。 |
| `--wasm-adapter <file>` | 仅适用于 `wasm32-wasip2` 的 `exe` 或 `dylib` 输出，覆盖组件编码时使用的 WASI Preview 1 适配器 `.wasm` 文件。 |
| `--wasm-js-asset <file>` | 仅适用于 `wasm32-js` 目标，声明需随输出一同携带的 JS 模块或静态资源文件（可重复指定，收集至 `<stem>.providers/`）。 |

### 运行时执行模式：WASI P1/P2、Reactor、Threads 与多栈并发 JSPI

`cangjie-runtime` 的 Wasm32 运行时（`runtime/src/wasm/`）内置了对以下宿主集成模式的支持：

1. **WASI Preview 1 Command 模式**：常规 `_start` 入口，启动期完成静态根注册、静态泛型 `TypeInfo` 初始化并启用 GC，执行 `main()` 后退出。
2. **WASI 0.2（Preview 2）Component 模式**：驱动先通过 `wasm-ld` 链接采用标准 Wasm `try_table` 异常处理的核心模块与按需提取的 `libcjcj-network.a`，随后自动串联 `wasm-tools component embed`（当指定 `--wasm-wit` 时）、`wasm-tools component new --adapt wasi_snapshot_preview1=<adapter>` 与 `wasm-tools validate`（对 Command 组件还会校验导出 `wasi:cli/run`），全部校验通过后才以原子方式发布目标 `.wasm` 组件文件。
3. **Reactor 库模式（`CjWasmReactor`）**：适用于被宿主多次按需调用导出函数的无 `_start` 长生命周期模块（含 `wasm32-wasip2 --output-type=dylib` Reactor 组件与 `wasm32-js --output-type=dylib` 模块），在入口处校验活跃纤程归属与未包装重入边界。
4. **WASI / JS Threads 模式（`CjWasmThreads`）**：启用 `--wasm-threads` 后通过 `_Thread_local` 维护每线程阴影根栈与堆锁同步，并支持锁保护的多线程终结器队列排空；在 `wasm32-js` 下使用带完成标签校验的 Worker 线程池，配合 `--wasm-jspi` 时可在浏览器主线程以非阻塞 `WebAssembly.Suspending` 方式等待 Worker 结束。
5. **JSPI 异步挂起与多栈并发隔离（`CjWasmJspi`）**：
   - **默认单栈非重叠守卫**：默认情况下通过 `cjw_jspi_call` 在异步宿主 import 前后保存并恢复当前线程的阴影根栈（`__cj_root_top`）与飞行中异常状态，并显式拦截同一线程上的重叠挂起以防覆盖共享的线性内存 `__stack_pointer`。
   - **实验性多栈并发 JSPI（`--experimental --wasm-stack-switching`）**：`v0.0.7` 在运行时引入每纤程（per-fiber）线性栈隔离机制（`cjw_jspi_entry` / `cjw_jspi_fiber_call` / `cjw_reactor_fiber_call`）。每次可挂起导出调用均在托管堆外分配独立的 16 字节对齐 **1 MiB 向下增长线性栈**（栈底带 4 KiB 哨兵保护区），在无栈帧（frameless）出入口边界精确切换 `__stack_pointer` 并校验纤程 owner；挂起期间纤程的独立阴影根链、TLAB、线程 ID 与异常对象保留在上下文注册表（`cjw_trace_contexts`）中供 GC 精确枚举，同时按 Worker 维护 `CJ_MCC_ExclusiveScope` 嵌套深度，在互斥作用域存活或挂起期间自动延后协作调度与终结器排空，从而安全支持多个异步 JSPI 导出并发交错挂起与同步/异步宿主重入。

---

## Wasm32 垃圾回收、终结器与运行时改进

不同于原生平台的 [分代并发 ZGC](../concurrency/zgc_runtime.md)，Wasm32 平台采用专为线性内存设计的**非移动精确标记-清除（Non-Moving Mark-Sweep）回收器**，并在 `v0.0.5`–`v0.0.6` 中持续完善了分配性能、对象生命周期语义与 `-O2` 代码生成可靠性：

- **线性内存堆布局与快速分配**：按 Wasm 页通过 `memory.grow` 按需扩展，内部划分为 4 KiB 块、分档小对象 size class、大对象连续块区间以及 8 字节粒度旁路位图；内置块内位图游标、4 级空闲区间索引、TLAB 批量分配与双位图交换（Double-Bitmap Swap）。
- **精确根发现与 `TypeInfo` 闭环**：编译器最后一个 IR Pass 自动插入**阴影根栈（Shadow Root Frame, `CjwRootFrame`）**，结合静态根表与运行时内部根槽位枚举根集合。`v0.0.6` 补齐了静态泛型 `TypeInfo` 启动期初始化，以及元组、函数类型、接口默认方法与泛型外层 `TypeInfo` 的运行时类型查询实现。
- **真实 Post-STW `~init()` 终结器与 ZGC 对齐的 `WeakRef` 清理（`v0.0.6`）**：GC 标记阶段按与 ZGC 一致的顺序先判定对象存活状态并清理已失效的 `WeakRef` 弱引用，随后在 STW 结束后安全执行带锁保护（兼容多线程）的对象 `~init()` 终结器排空，避免在回收锁内重入托管代码。
- **OOM 兜底回收（Last-Ditch GC，`v0.0.6`）**：线性内存无法继续扩容或慢路径分配失败前，运行时会按单次 `AllocSlow` 追踪状态强制执行一次兜底全堆回收，确认确实无法腾出空间后才报告 OOM。
- **Wasm32 `-O2` 8 字节对象头 Pass 修复（`v0.0.6`）**：修正所有仓颉 LLVM 优化 Pass 中假定 16 字节原生对象头的偏移计算，统一遵循 Wasm32 的 8 字节对象头布局，保障标准库与用户代码在 `-O2` 下的正确性。
- **标准 POSIX 接口清理与 SIMD128 加速（`v0.0.6`）**：运行时休眠与熵源统一迁移至标准 POSIX `clock_nanosleep`（附带 `__muloti4` 支撑）与 `getentropy`，替换旧版 WASI 私有封装；字符串高频操作启用 Wasm SIMD128 向量化加速，WASI 下 `std.env` 补齐工作目录与临时目录等目录 API。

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

## 标准库支持矩阵（`v0.0.7`）

以下支持清单与 `cangjie-runtime` 源码中的 `WasmStdPackages.cmake` 严格一致：

- **`wasm32-wasip2`**：共内置 **37 个 `std.*` 包**（在 `wasm32-wasi` 全部 36 个包基础上新增基于 `wasi:sockets` 的 **`std.net`**）。
- **`wasm32-wasi`**：共内置 **36 个 `std.*` 包**（35 个通用包 + WASI 文件系统 `std.fs`）。
- **`wasm32-js`**：共内置 **35 个 `std.*` 包**（`v0.0.7` 新增无文件系统依赖的进程内 **`std.unittest`** 运行器，仅不含 `std.fs` 与 `std.net`）。

| 分类 | 标准库包 | `wasm32-wasi` | `wasm32-wasip2` | `wasm32-js` | 说明 |
|---|---|---|---|---|---|
| **核心与语言基础** | `std`、`std.core`、`std.overflow`、`std.convert`、`std.unicode` | ✅ | ✅ | ✅ | 完整支持语言核心类型、异常（Wasm EH）与 Wasm SIMD128 加速字符串处理 |
| **数据结构与算法** | `std.collection`、`std.collection.concurrent`、`std.sort`、`std.binary`、`std.math`、`std.math.numeric`、`std.random` | ✅ | ✅ | ✅ | 纯计算集合、并发集合与跨包内联大小端读写均可用 |
| **I/O、环境与时间** | `std.console`、`std.io`、`std.env`、`std.argopt`、`std.time` | ✅ | ✅ | ✅ | 基于 WASI Preview 1/2 或 JS 宿主适配与标准 POSIX `clock_nanosleep` 实现 |
| **文件系统** | `std.fs` | ✅ | ✅ | ❌ | 依赖 WASI 宿主预打开目录（preopened dirs） |
| **网络套接字** | `std.net`（`v0.0.7` 新增 WASI 0.2） | ❌ | ✅ | ❌ | 基于 WASI 0.2 `wasi:sockets` 实现 TCP/UDP 套接字（支持 IPv6 scope ID 保留与有界 TCP 写入） |
| **正则与文本匹配** | `std.regex` | ✅ | ✅ | ✅ | 静态交叉编译纯 C **PCRE2**，无需外部动态库 |
| **引用、对象池与运行时** | `std.ref`、`std.objectpool`、`std.runtime` | ✅ | ✅ | ✅ | `std.ref` 支持 ZGC 对齐的真实 `WeakRef` 清理；`std.runtime` 返回真实 Wasm GC / 堆 / 线程统计 |
| **并发与同步** | `std.sync`、`std.concurrent`、`std.interop` | ✅ | ✅ | ✅ | 支持同步原语、`Timer` 等高层并发工具与跨语言互操作基础类型 |
| **数据库抽象接口** | `std.database`、`std.database.sql` | ✅ | ✅ | ✅ | 通用 SQL 接口与驱动注册抽象可用 |
| **基础密码学** | `std.crypto`、`std.crypto.cipher`、`std.crypto.digest` | ✅ | ✅ | ✅ | 基础加解密与摘要接口（配合 `stdx.crypto.*` 可使用完整算法实现） |
| **单元测试支撑与进程内运行器** | `std.unittest`（`v0.0.7` 新增 `wasm32-js`）、`std.unittest.{common,diff,mock,mock.internal,prop_test}` | ✅ | ✅ | ✅ | 宏展开在宿主端执行，三个 Wasm 目标均支持以 `--test` 直接在进程内执行 `@Test` 测试套件（`wasm32-js` 采用纯内存无文件系统实现） |
| **进程与动态反射** | `std.process`、`std.posix`、`std.reflect` | ❌ | ❌ | ❌ | WebAssembly 沙箱不支持宿主子进程派生、完整 POSIX 进程控制、动态库加载与动态反射 |

> **当前 Wasm32 运行时已知边界**
>
> - 不支持 [Local Mode](../local_mode/local_mode.md)（`--enable-local-mode` 在 Wasm32 目标上会被编译器显式拒绝）。
> - `wasm32-wasip2` 组件当前不支持 `--wasm-threads`。
> - Wasm32 GC 为非移动、非分代、单周期同步 Mark-Sweep；线性内存按 WebAssembly 规范只增不减（回收空间留在堆内部空闲表复用，不归还宿主）。
> - 不支持动态库运行时加载（`LoadCJLibrary`）与 `std.reflect` 动态元数据反射；`WeakRef` 弱引用清理与 post-STW `~init()` 终结器已自 `v0.0.6` 起完整可用。

---

## 使用独立 Wasm32 `stdx` 扩展库

每次发布均附带一份平台无关的独立扩展库归档 **`cjcj-stdx-<version>-wasm.zip`**（构建脚本默认面向三大 Wasm 目标生成静态 `.cjo` 与 `.a` 产物）：

- `wasm32_wasip2_cjnative/static/stdx/`：**25 个 `stdx.*` 包**（`v0.0.7` 新增 `stdx.net` 与 `stdx.net.http`）
- `wasm32_wasi_cjnative/static/stdx/`：**23 个 `stdx.*` 包**
- `wasm32_js_cjnative/static/stdx/`：**20 个 `stdx.*` 包**

### Wasm32 `stdx` 包支持清单

| 分类 | `stdx` 包 | `wasm32-wasi` | `wasm32-wasip2` | `wasm32-js` | 说明 |
|---|---|---|---|---|---|
| **顶层与编解码** | `stdx`、`stdx.encoding`、`stdx.encoding.base64`、`stdx.encoding.hex`、`stdx.encoding.url`、`stdx.encoding.json`、`stdx.encoding.json.stream` | ✅ | ✅ | ✅ | 完整支持 Base64 / Hex / URL 与流式/DOM JSON 解析序列化 |
| **序列化** | `stdx.serialization`、`stdx.serialization.serialization` | ✅ | ✅ | ✅ | 通用 `Serializable` / `DataModel` 序列化框架 |
| **日志与字符串驻留** | `stdx.log`、`stdx.logger`、`stdx.string_intern` | ✅ | ✅ | ✅ | 结构化日志与字符串池缓存 |
| **纯 C99 密码学** | `stdx.crypto`、`stdx.crypto.common`、`stdx.crypto.digest`、`stdx.crypto.crypto` | ✅ | ✅ | ✅ | 零 OpenSSL 依赖：`digest` 内置纯 C99 **MD5 / SHA-1 / SHA-224 / SHA-256 / SHA-384 / SHA-512 / SM3 / HMAC**；`crypto` 内置纯 C99 **`SecureRandom`** 与国密 **`SM4`**（ECB / CBC / CTR / OFB / CFB128 / GCM） |
| **Effect 与 Actors** | `stdx.effect`、`stdx.actors` | ✅ | ✅ | ✅ | 代数效应处理与 Actor 并发抽象（`stdx.actors.macros` 宏包仍在宿主侧展开） |
| **压缩（zlib）** | `stdx.compress.zlib` | ✅ | ✅ | ✅ | 基于内置静态交叉编译 **zlib**，支持 gzip / deflate 压缩解压 |
| **压缩（tar / 顶层）** | `stdx.compress`、`stdx.compress.tar` | ✅ | ✅ | ❌ | 依赖 WASI `std.fs` 文件系统读写 |
| **测试扩展** | `stdx.unittest` | ✅ | ✅ | ✅ | 扩展测试辅助能力 |
| **测试数据驱动** | `stdx.unittest.data` | ✅ | ✅ | ❌ | 依赖 WASI `std.fs` 读取测试数据文件 |
| **HTTP 客户端（WASI 0.2）** | `stdx.net`、`stdx.net.http`（`v0.0.7` 新增） | ❌ | ✅ | ❌ | 基于 `wasi:http/outgoing-handler` 的宿主托管 HTTP/HTTPS 客户端（通过 `ClientBuilder().build()` 构建，单请求/响应体缓冲上限 64 MiB，默认读写超时 15 秒，遵循宿主流式回压与提前响应处理；不含服务端、WebSocket、代理或自定义 TLS 配置） |
| **TLS / X.509 / 编译器工具** | `stdx.net.tls`、`stdx.crypto.{x509,keys}`、`stdx.fuzz`、`stdx.chir`、`stdx.syntax`、`stdx.dynamicLoader` | ❌ | ❌ | ❌ | 依赖原生 OpenSSL、宿主进程控制或动态库加载 |

### 下载并在命令行中链接 Wasm32 `stdx`

1. 下载并解压 `cjcj-stdx-0.0.7-wasm.zip`：

```bash
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.7/cjcj-stdx-0.0.7-wasm.zip
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.7/cjcj-stdx-0.0.7-wasm.zip.sha256
sha256sum -c cjcj-stdx-0.0.7-wasm.zip.sha256

unzip cjcj-stdx-0.0.7-wasm.zip -d "$HOME/.local/cjcj-stdx-wasm"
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

针对 `wasm32-wasip2` 目标，将目录前缀切换为 `wasm32_wasip2_cjnative/static/stdx` 即可使用 `stdx.net.http` 发起由宿主托管 TLS 与连接池的 HTTP/HTTPS 请求：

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
```

---

## WASI 0.3 与后续演进路线（`v0.0.8+`）

在 `v0.0.7` 完成 WASI 0.2 Component Model（`std.net` + `stdx.net.http`）、`@JS[global / property / getter / setter]` 以及多栈并发 JSPI 运行时隔离的基础上，后续版本将围绕以下方向持续演进：

1. **WASI 0.3 原生异步流与服务端组件世界**：跟进 WASI 0.3 原生 `stream` / `future` 异步 I/O 接口，并扩展面向边缘无服务器网关的 `wasi:http/incoming-handler` 服务端组件支持。
2. **多栈并发 JSPI 编译器自动化稳定化**：在现有 `--wasm-stack-switching` 运行时纤程栈契约基础上打磨编译器全自动跨调用链纤程克隆与重入优化，逐步推进脱离 `--experimental` 门控。
3. **体积与吞吐深度优化**：推进叶子函数阴影根栈帧（`CjwRootFrame`）省略、结合 LLVM 23 `-Oz`、Tail Call、Wide Arithmetic 与 FP16 SIMD 持续压缩 `.wasm` 分发体积并提升计算吞吐。
