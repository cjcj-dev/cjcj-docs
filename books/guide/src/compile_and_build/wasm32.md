# WebAssembly (Wasm32) 开发指南

`cjcj` 内置端到端的 **WebAssembly (`wasm32`)** 编译后端与专用运行时，无需依赖外部 Emscripten 工具链即可直接将仓颉代码编译为独立 `.wasm` 模块，并在 WASI 宿主（Node.js / Wasmtime 等）或浏览器 / Node.js JS 环境中运行。

在 **`v0.0.6`** 中，Wasm32 生态迎来全面扩展：

- **`wasm32-wasi`** 内置 **36 个 `std.*` 标准库包**（新增并发集合、对象池、数据库抽象、`WeakRef`、运行时统计、静态纯 C PCRE2 正则与进程内 `std.unittest` 测试框架）。
- **`wasm32-js`** 内置 **34 个 `std.*` 标准库包**，并与 `wasm32-wasi` 一同预打包进全部三个 `*-wasm` 正式发行 SDK。
- 新增独立扩展库归档 **`cjcj-stdx-<version>-wasm.zip`**，为 `wasm32-wasi` 提供 **23 个 `stdx.*` 包**、为 `wasm32-js` 提供 **20 个 `stdx.*` 包**（涵盖 JSON、编解码、日志、Effect、Actors、纯 C99 摘要/国密 SM4 加密与内置静态 zlib 压缩等）。

---

## 获取 Wasm32 工具链

### 1. 通过 `cjv` 安装 Wasm32 目标（推荐）

如已安装版本管理器 [`cjv`](https://github.com/Zxilly/cjv)（参见 [安装与环境配置](../first_understanding/install.md)），可直接一条命令为 `cjcj` 通道添加 `wasm` 交叉编译目标（如需 `stdx` 可一并附加 `-c stdx`）：

```bash
cjv install cjcj -t wasm
```

### 2. 手动下载 `-wasm` 整合 SDK（备选）

也可从 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases/latest) 手动下载对应宿主平台的 `-wasm` 整合包。三个发行目标（`linux-x64-wasm`、`darwin-arm64-wasm`、`win32-x64-wasm`）均包含完整宿主 SDK、**`wasm32-wasi`（36 个 `std.*` 包）与 `wasm32-js`（34 个 `std.*` 包）双目标预编译标准库及运行时**、`wasm-ld`、`wasi-sysroot` 21.0 以及内置 WASI 运行脚本 `tools/wasm/run_wasi.mjs`：

- Linux x64（`linux-x64-wasm`）：`cjcj-0.0.6-linux-x64-wasm.tar.gz`
- macOS Apple Silicon（`darwin-arm64-wasm`）：`cjcj-0.0.6-darwin-arm64-wasm.tar.gz`
- Windows x64（`win32-x64-wasm`）：`cjcj-0.0.6-windows-x64-wasm.zip`

解压并激活 `envsetup` 即可开始编译（安装方法见 [安装与环境配置](../first_understanding/install.md)，其他目标的交叉编译包见 [交叉编译](./cross_compilation.md)）。

> **自定义 WASI SDK 兼容性**：若通过 `--sysroot` 指向较新版本的独立 WASI SDK（如 WASI SDK 22+），`cjc` 驱动除查找传统的 `lib/wasm32-wasi` 外，现已兼容自动检索 `lib/wasm32-wasip1` 与 `lib/wasm32-wasip1-threads` 库目录。

### 3. 下载独立 Wasm32 `stdx` 扩展库（可选）

如需在 Wasm32 项目中使用 `stdx.encoding.json`、`stdx.crypto.*`、`stdx.compress.zlib`、`stdx.effect` 等扩展库，额外下载平台无关的独立扩展包：

- `cjcj-stdx-0.0.6-wasm.zip`（附带 `.sha256` 校验文件）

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

### 2. 编译并运行 `wasm32-js` 模块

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

编译完成后会同时产出 `hello_js.wasm`、配套的 ES Module 适配脚本 `hello_js.mjs` 以及 TypeScript 类型声明 `hello_js.d.mts`，可直接在 Node.js 中运行或由浏览器 / 打包工具导入：

```bash
node hello_js.mjs
```

若需要在仓颉与 JavaScript 之间双向导入/导出函数、类、结构体与异步接口（`@JS` / `@JSExport`），以及了解 `.mjs` 适配器 API 与静态库资源合并机制，请参见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)。

---

## Wasm32 编译选项与执行模型

### 目标 Triple 与特性选项

| 选项 | 说明 |
|---|---|
| `--target=wasm32-wasi` | 标准 WASI Preview 1 目标（同时支持 `wasm32-wasip1`、`wasm32-unknown-wasi`、`wasm32-unknown-wasip1`），默认产出独立 WASI Command 可执行模块，内置 36 个 `std.*` 包（含 `std.fs` 与 `std.unittest`）。 |
| `--target=wasm32-js` | 面向浏览器 / JS 宿主的目标（同时支持 `wasm32-unknown-js`），激活 `@JS` / `@JSExport` 互操作注解（参见 [仓颉-JavaScript（Wasm）互操作](../FFI/cangjie-wasm-js.md)），内置 34 个 `std.*` 包并自动生成 `.mjs` 宿主适配脚本与 `.d.mts` 类型声明；可配合 `--wasm-js-asset` 打包额外 JS / 静态资源，随全部三个 `*-wasm` SDK 一同分发。 |
| `--wasm-threads` | 仅适用于 Wasm 目标，启用 WebAssembly Threads（原子指令与共享线性内存），链接 `wasm32-wasi-threads` 运行时。 |
| `--wasm-tail-call` | 仅适用于 Wasm 目标，启用 WebAssembly Tail Call 扩展指令。 |
| `--wasm-relaxed-simd` | 仅适用于 Wasm 目标，启用 WebAssembly Relaxed SIMD 扩展指令。 |
| `--wasm-js-asset <file>` | 仅适用于 `wasm32-js` 目标，声明需随输出一同携带的 JS 模块或静态资源文件（可重复指定，收集至 `<stem>.providers/`）。 |

### 运行时执行模式：WASI、Reactor、Threads 与 JSPI

`cangjie-runtime` 的 Wasm32 运行时（`runtime/src/wasm/`）内置了对以下宿主集成模式的支持：

1. **WASI Command 模式**：常规 `_start` 入口，启动期完成静态根注册、静态泛型 `TypeInfo` 初始化并启用 GC，执行 `main()` 后退出。
2. **Reactor 库模式（`CjWasmReactor`）**：适用于被宿主多次按需调用导出函数的无 `_start` 长生命周期模块。
3. **WASI / JS Threads 模式（`CjWasmThreads`）**：启用 `--wasm-threads` 后通过 `_Thread_local` 维护每线程阴影根栈与堆锁同步，并支持锁保护的多线程终结器队列排空，完整通过 `wasi-threads` 与 `js-threads` 测试套件。
4. **JSPI 异步挂起集成与上下文切换守卫（`CjWasmJspi`）**：通过 `cjw_jspi_call` 桥接 WebAssembly JavaScript Promise Integration（JSPI），在调用可能挂起引擎栈的异步宿主 import 前后执行线程上下文切换，保存并恢复当前线程的阴影根栈（`__cj_root_top`）与飞行中异常状态，避免异步挂起期间发生 GC 漏根。
   - **重叠挂起守卫**：由于 JSPI 仅切换 Wasm 引擎栈而不自动切分线性内存 `__stack_pointer`，`v0.0.6` 在运行时显式强化了上下文切换守卫——同一线程仅允许**单层非重叠** JSPI 挂起；若在前一次挂起尚未恢复前发起第二次重叠挂起，运行时会主动拒绝并触发 trap 以防止栈帧覆盖。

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

## 标准库支持矩阵（`v0.0.6`）

以下支持清单与 `cangjie-runtime` 源码中的 `WasmStdPackages.cmake` 严格一致：

- **`wasm32-wasi`**：共内置 **36 个 `std.*` 包**（34 个通用包 + WASI 专属的 `std.fs`、`std.unittest`）。
- **`wasm32-js`**：共内置 **34 个 `std.*` 包**（不含依赖文件系统的 `std.fs` 与 `std.unittest`）。

| 分类 | 标准库包 | `wasm32-wasi` | `wasm32-js` | 说明 |
|---|---|---|---|---|
| **核心与语言基础** | `std`、`std.core`、`std.overflow`、`std.convert`、`std.unicode` | ✅ | ✅ | 完整支持语言核心类型、异常（Wasm EH）与 Wasm SIMD128 加速字符串处理 |
| **数据结构与算法** | `std.collection`、`std.collection.concurrent`（`v0.0.6` 新增）、`std.sort`、`std.binary`、`std.math`、`std.math.numeric`、`std.random` | ✅ | ✅ | 纯计算集合与并发集合均可用 |
| **I/O、环境与时间** | `std.console`、`std.io`、`std.env`（`v0.0.6` 增强 WASI 目录 API）、`std.argopt`、`std.time` | ✅ | ✅ | 基于 WASI Preview 1 / JS 宿主适配与标准 POSIX `clock_nanosleep` 实现 |
| **文件系统** | `std.fs` | ✅ | ❌ | 依赖 WASI 宿主预打开目录（preopened dirs） |
| **正则与文本匹配** | `std.regex`（`v0.0.6` 新增） | ✅ | ✅ | 静态交叉编译纯 C **PCRE2**，无需外部动态库 |
| **引用、对象池与运行时** | `std.ref`、`std.objectpool`、`std.runtime`（均于 `v0.0.6` 新增） | ✅ | ✅ | `std.ref` 支持 ZGC 对齐的真实 `WeakRef` 清理；`std.runtime` 返回真实 Wasm GC / 堆 / 线程统计 |
| **并发与同步** | `std.sync`、`std.concurrent`（`v0.0.6` 新增）、`std.interop` | ✅ | ✅ | 支持同步原语、`Timer` 等高层并发工具与跨语言互操作基础类型 |
| **数据库抽象接口** | `std.database`、`std.database.sql`（`v0.0.6` 新增） | ✅ | ✅ | 通用 SQL 接口与驱动注册抽象可用 |
| **基础密码学** | `std.crypto`、`std.crypto.cipher`、`std.crypto.digest` | ✅ | ✅ | 基础加解密与摘要接口（配合 `stdx.crypto.*` 可使用完整算法实现） |
| **单元测试框架** | `std.unittest.{common,diff,mock,mock.internal,prop_test}` | ✅ | ✅ | 宏展开在宿主端执行，测试支撑库运行于 Wasm32 |
| **进程内 `@Test` 运行器** | `std.unittest`（`v0.0.6` 新增） | ✅ | ❌ | 支持在 `wasm32-wasi` 中以进程内模式直接执行 `@Test` 测试套件并输出报告（依赖 `std.fs`） |
| **网络、进程与动态反射** | `std.net`、`std.process`、`std.posix`、`std.reflect` | ❌ | ❌ | 受限 WASI Preview 1 缺乏完整套接字/进程派生能力，且不支持动态加载与反射 |

> **当前 Wasm32 运行时已知边界**
>
> - 不支持 [Local Mode](../local_mode/local_mode.md)（`--enable-local-mode` 在 Wasm32 目标上会被编译器显式拒绝）。
> - Wasm32 GC 为非移动、非分代、单周期同步 Mark-Sweep；线性内存按 WebAssembly 规范只增不减（回收空间留在堆内部空闲表复用，不归还宿主）。
> - 不支持动态库加载（`LoadCJLibrary`）与 `std.reflect` 动态元数据反射；`WeakRef` 弱引用清理与 post-STW `~init()` 终结器已自 `v0.0.6` 起完整可用。

---

## 使用独立 Wasm32 `stdx` 扩展库

自 `v0.0.6` 起，每次发布都会附带一份平台无关的独立扩展库归档 **`cjcj-stdx-<version>-wasm.zip`**，内部同时预置了 `wasm32-wasi` 与 `wasm32-js` 两个目标的静态 `.cjo` 与 `.a` 产物：

- `wasm32_wasi_cjnative/static/stdx/`：**23 个 `stdx.*` 包**
- `wasm32_js_cjnative/static/stdx/`：**20 个 `stdx.*` 包**

### Wasm32 `stdx` 包支持清单

| 分类 | `stdx` 包 | `wasm32-wasi` | `wasm32-js` | 说明 |
|---|---|---|---|---|
| **顶层与编解码** | `stdx`、`stdx.encoding`、`stdx.encoding.base64`、`stdx.encoding.hex`、`stdx.encoding.url`、`stdx.encoding.json`、`stdx.encoding.json.stream` | ✅ | ✅ | 完整支持 Base64 / Hex / URL 与流式/DOM JSON 解析序列化 |
| **序列化** | `stdx.serialization`、`stdx.serialization.serialization` | ✅ | ✅ | 通用 `Serializable` / `DataModel` 序列化框架 |
| **日志与字符串驻留** | `stdx.log`、`stdx.logger`、`stdx.string_intern` | ✅ | ✅ | 结构化日志与字符串池缓存 |
| **纯 C99 密码学** | `stdx.crypto`、`stdx.crypto.common`、`stdx.crypto.digest`、`stdx.crypto.crypto` | ✅ | ✅ | 零 OpenSSL 依赖：`digest` 内置纯 C99 **MD5 / SHA-1 / SHA-224 / SHA-256 / SHA-384 / SHA-512 / SM3 / HMAC**；`crypto` 内置纯 C99 **`SecureRandom`** 与国密 **`SM4`**（ECB / CBC / CTR / OFB / CFB128 / GCM） |
| **Effect 与 Actors** | `stdx.effect`、`stdx.actors` | ✅ | ✅ | 代数效应处理与 Actor 并发抽象（`stdx.actors.macros` 宏包仍在宿主侧展开） |
| **压缩（zlib）** | `stdx.compress.zlib` | ✅ | ✅ | 基于内置静态交叉编译 **zlib**，支持 gzip / deflate 压缩解压 |
| **压缩（tar / 顶层）** | `stdx.compress`、`stdx.compress.tar` | ✅ | ❌ | 依赖 WASI `std.fs` 文件系统读写 |
| **测试扩展** | `stdx.unittest` | ✅ | ✅ | 扩展测试辅助能力 |
| **测试数据驱动** | `stdx.unittest.data` | ✅ | ❌ | 依赖 WASI `std.fs` 读取测试数据文件 |
| **网络 / TLS / X.509 / 编译器工具** | `stdx.net.*`、`stdx.crypto.{x509,keys}`、`stdx.fuzz`、`stdx.chir`、`stdx.syntax`、`stdx.dynamicLoader` | ❌ | ❌ | 依赖原生套接字、OpenSSL 或动态库加载 |

### 下载并在命令行中链接 Wasm32 `stdx`

1. 下载并解压 `cjcj-stdx-0.0.6-wasm.zip`：

```bash
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-stdx-0.0.6-wasm.zip
curl -fLO https://github.com/cjcj-dev/cjcj/releases/download/v0.0.6/cjcj-stdx-0.0.6-wasm.zip.sha256
sha256sum -c cjcj-stdx-0.0.6-wasm.zip.sha256

unzip cjcj-stdx-0.0.6-wasm.zip -d "$HOME/.local/cjcj-stdx-wasm"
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

---

## WASI 0.2 / 0.3 与后续演进路线（`v0.0.7+`）

围绕 WebAssembly 生态，以下方向规划在 **`v0.0.7+`** 及后续版本中持续推进：

1. **WASI 0.2 / 0.3 与 Component Model**：接入 WebAssembly Component Model（WIT 接口绑定），引入 `wasi:sockets` 与 `wasi:http` 能力，打通 Wasm32 下的网络客户端/服务端（`std.net` 与 `stdx.net.http`），并跟进 WASI 0.3 原生 `stream` / `future` 异步 I/O 接口。
2. **异步栈切换与并发 JSPI**：引入多段线性栈管理与 Wasm 异步栈切换（Stack Switching）能力，解除当前单层非重叠 JSPI 挂起限制，为浏览器及边缘网关的高并发异步互操作铺平道路。
3. **体积与性能持续优化**：结合 LLVM 23 `-Oz`、Wasm Tail Call、Relaxed SIMD 与更细粒度的死代码裁剪进一步压缩 `.wasm` 分发体积并提升计算密集场景吞吐。
