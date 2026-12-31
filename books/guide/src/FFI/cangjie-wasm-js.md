# 仓颉-JavaScript（Wasm）互操作

面向浏览器与 Node.js 等 JavaScript 宿主环境，仓颉在 `wasm32-js` 目标下内置 `@JS` 与 `@JSExport` 注解，提供从 ES 模块或宿主全局对象（`globalThis`）导入函数、类型、变量与属性访问器，以及向 JavaScript 导出仓颉声明的双向互操作能力，并自动生成支持流式编译（`WebAssembly.compileStreaming`）且兼容现代打包器的 ES Module 适配脚本（`.mjs`）与 TypeScript 类型声明（`.d.mts`）。

## 目标激活与标识符隔离

内置的 `@JS` 与 `@JSExport` 注解仅在目标平台为 `--target=wasm32-js` 或 `--target=wasm32-unknown-js` 时激活。

- 在原生目标（Linux、macOS、Windows、Android、iOS、OpenHarmony）以及 `--target=wasm32-wasi`、`--target=wasm32-wasip2`、`--target=wasm32-wasip3` 目标下，`JS` 与 `JSExport` 保持为普通标识符或用户自定义宏名，不会与已有代码或宏定义产生命名冲突。
- 跨平台项目中可配合条件编译 `@When[wasm32_js]`（启用实验性多栈 JSPI 时可额外配合 `@When[wasm_stack_switching]`，参见[条件编译](../compile_and_build/conditional_compilation.md)）隔离 Wasm/JS 互操作代码。

## 从 JavaScript 导入：`@JS`

使用 `@JS[...]` 修饰顶层 `foreign` 声明（或修饰 `@JS foreign` 类/接口中的成员），可将 JavaScript 模块导出、宿主全局对象符号以及对象属性读写直接映射到仓颉代码中。

### 语法与选项

`@JS` 必须采用方括号参数形式 `@JS[...]`：

- 不允许使用圆括号 `@JS(...)`；
- 不允许空参数列表 `@JS[]`；
- 选项中的字符串字面量不允许包含字符串插值（`${...}`）。

支持的选项如下：

| 选项 | 是否必填 | 说明 |
|---|---|---|
| `module: "..."` | 顶层与 `global` 二选一 | 指定目标 ES 模块说明符。支持包根目录内的相对路径（如 `"./host.mjs"`）以及宿主模块说明符（如 `"node:fs"`）。拒绝 `file:`、`data:`、`javascript:` 协议以及包含 `..` 越界路径的说明符；不可与 `global` 同时指定，也不可用于外部类/接口的成员注解。 |
| `global` / `global: true` / `global: "..."` | 顶层与 `module` 二选一 | 直接从宿主全局对象 `globalThis`（简写 `@JS[global]` 或 `@JS[global: true]`）或其下点分路径对象（如 `@JS[global: "Math"]`、`@JS[global: "hostApi.counter"]`）导入函数、类、接口或属性，无需额外 provider 模块资源。路径各段须为合法 JS 标识符，且拒绝 JS 保留字、`eval` 及原型链属性名（`__proto__`、`prototype`、`constructor`）。 |
| `name: "..."` 或位置字符串 | 可选 | 指定 JS 侧对应的导出名、全局符号名或对象属性名（例如 `@JS[module: "./host.mjs", name: "nowMs"]`、`@JS["nowMs", module: "./host.mjs"]` 或 `@JS[getter, name: "size"]`）。省略时默认与仓颉声明同名。 |
| `property` / `property: true\|false` | 可选 | 将外部函数、外部变量或 `@JS foreign` 类/接口的实例成员映射为宿主对象属性访问。用于函数或实例方法时按参数个数区分：0 参数为读取（返回非 `Unit` 值），1 参数为写入（返回 `Unit`）。不可与 `getter`、`setter` 或 `async: true` 同时使用。 |
| `getter` / `getter: true\|false` | 可选 | 将 0 参数且返回非 `Unit` 值的外部函数或实例方法映射为宿主属性读取（`owner[name]`）；用于外部变量或属性声明时须与声明可变性一致。不可与 `property` 或 `async: true` 同时使用。 |
| `setter` / `setter: true\|false` | 可选 | 将单参数且返回 `Unit` 的外部函数或实例方法映射为宿主属性写入（`owner[name] = value`）。顶层属性写入仅允许配合 `global` 使用（ES 模块导出绑定为只读）。不可与 `property` 或 `async: true` 同时使用。 |
| `async: true\|false` | 可选 | 默认 `false`。设为 `true` 时通过 WebAssembly JSPI（`WebAssembly.Suspending`）桥接返回 `Promise` 的异步 JS 函数或方法，仅允许用于顶层函数或类型方法（不可用于属性访问器或成员级 `@JS[...]` 注解）。 |

### 放置规则与调用语义

顶层 `@JS` 允许修饰以下外部声明：

- `foreign func`
- `foreign class`
- `foreign interface`
- `foreign let`
- `foreign var`

此外，在 `@JS foreign class` 与 `@JS foreign interface` 内部，允许声明实例方法、静态方法（仅 `class`）、构造函数（仅 `class`）以及无函数体的 `prop` / `mut prop` 属性签名，并可在实例 `func` 或 `prop` / `mut prop` 成员上使用 `@JS[property / getter / setter, name: "..."]` 自定义宿主属性访问映射（成员级 `@JS[...]` 继承所属类型的模块或全局对象来源，不得指定 `module`、`global` 或 `async`）。

具体约束如下：

1. **不允许块形式与枚举**：不支持 `@JS foreign { ... }` 块，也不支持 `foreign enum`。
2. **外部变量与属性访问语义**：
   - `foreign let` 与 `foreign var` 必须显式标注非 `Unit` 的值类型且不能包含初始化表达式，也不允许携带 Local Mode 模态修饰。
   - 配合 `global` / `global: "..."` 时，`foreign let` / `foreign var` 直接读写 `globalThis`（或指定点分全局对象）上的同名属性；适配器在每次调用或读写时动态解析全局对象路径，调用全局对象方法时自动保持所属对象作为 `this` 接收者，实例化全局类时通过 `Reflect.construct` 调用构造函数。
   - 配合 `module: "..."` 时，`foreign let` 读取模块导出的常量/只读绑定；由于 ES 模块命名空间导出不可直接从外部重新赋值，`foreign var` 要求对应 JS 模块导出包含 `{ get(), set(v) }` 的访问器对象，且顶层 `setter` / 单参 `property` 写入函数不允许指向 `module`。
   - 属性访问器（`property`、`getter`、`setter` 及成员 `prop` / `mut prop`）仅支持非泛型的实例成员或顶层函数/变量，不支持 `static` 属性或 `async: true` 访问器，且映射到宿主对象的属性名同样拒绝 JS 保留字、`eval` 与原型链属性名。
3. **参数形式**：`@JS foreign` 函数与方法仅支持非泛型、无模态修饰的固定位置参数，不支持命名参数、默认参数或变长参数。
4. **无需 `unsafe`**：调用 `@JS foreign` 函数、方法或读写外部变量与属性均不需要 `unsafe` 块包裹。
5. **宿主句柄生命周期**：`@JS foreign class` 与 `@JS foreign interface` 会在仓颉侧自动合成 `dispose(): Unit` 方法与 `~init()` 终结器。调用方可通过 `dispose()` 主动释放底层 JS 宿主句柄；若未显式释放，对象在仓颉 GC 回收时也会由 `~init()` 清理句柄。

### 全局对象与属性访问器示例

以下示例无需编写任何额外 JS provider 文件，直接访问 `globalThis.parseInt`、`Math.hypot`、嵌套全局对象 `globalThis.hostApi.counter` 以及全局宿主类 `HostBox` 的属性与方法：

```cangjie
@JS[global]
foreign func parseInt(text: String): Int32

@JS[global: "Math"]
foreign func hypot(a: Float64, b: Float64): Float64

@JS[global: "hostApi.counter"]
foreign var total: Int32

@JS[global: "hostApi.counter", property, name: "label"]
foreign func readLabel(): String

@JS[global: "hostApi.counter", getter, name: "total"]
foreign func getTotal(): Int32

@JS[global: "hostApi.counter", setter, name: "total"]
foreign func setTotal(n: Int32): Unit

@JS[global]
public foreign class HostBox {
    public init(n: Int32)
    public mut prop n: Int32
    @JS[getter, name: "size"] public func getSize(): Int32
    @JS[setter, name: "size"] public func setSize(n: Int32): Unit
    public static func sum(a: Int32, b: Int32): Int32
}
```

## 向 JavaScript 导出：`@JSExport`

使用 `@JSExport` 修饰仓颉声明，可将其导出给 JavaScript 宿主调用，并在编译产出中自动生成对应的 `.mjs` 绑定代码与 `.d.mts` 类型声明。

### 语法与选项

`@JSExport` 支持无参形式 `@JSExport` 以及方括号形式 `@JSExport[...]`：

| 选项 | 适用位置 | 说明 |
|---|---|---|
| `name: "..."` 或位置字符串 | 顶层声明、成员 | 指定导出到 JS 侧的名称（如 `@JSExport[name: "addNumbers"]` 或 `@JSExport["addNumbers"]`）。必须是合法的 JS 标识符，且不能为 `"default"`、JavaScript 保留字或适配器内置辅助函数名（如 `load`、`run`、`init`、`dispose`、`getWasmMemory`、`byteView`、`allocateByteView` 等）。 |
| `async: true\|false` | 函数、方法 | 默认 `false`。设为 `true` 时使用 WebAssembly JSPI（`WebAssembly.promising`）包装导出入口，在 JS 侧返回 `Promise<T>`。 |
| `ignore` / `ignore: true` / `Invisible` | 导出类型成员 | 排除该成员不向 JS 导出，仅允许用于被 `@JSExport` 修饰的 `class`、`struct`、`interface` 内部成员。 |

### 放置规则与映射行为

`@JSExport` 允许修饰顶层非 `foreign`、非泛型的 `func`、`class`、`struct`、`interface`、`let`、`var`、`const`（单变量名声明），以及被导出类型内部的成员。

具体约束与行为如下：

1. **禁止导出的声明**：不允许修饰 `enum`、`type` 类型别名、`main()` 入口函数或解构变量声明。
2. **顶层变量访问器**：顶层 `let x` / `const x` 导出为只读访问器 `getX()`；顶层 `var x` 导出为读写访问器 `getX()` 与 `setX(v)`。
3. **`struct` 映射策略**：
   - **纯数据 `struct`**（仅承载值字段、无需句柄状态）按值拷贝映射为普通 JS 对象；
   - **有状态 `struct`**（包含可变状态或需要维持实例身份的方法）映射为基于句柄的 JS 类，提供 `.dispose()` 与 `.release()` 方法释放句柄。
4. **`class` 映射策略**：映射为规范的 JS 包装类，提供 `.release()` 与 `.dispose()` 用于显式释放，并注册 JS `FinalizationRegistry` 在宿主对象被 JS GC 回收时自动归还仓颉侧句柄。
5. **函数重载**：仅当各重载签名在 JS 侧可观测的参数类型互不相交时才允许导出重载。例如 `Bool`（`boolean`）与 `Int32`（`number`）可以共存，而 `Int32` 与 `Float64` 在 JS 中均对应 `number`，编译器会拒绝此类存在歧义的重载导出。
6. **边界类型限制**：
   - 不支持泛型函数或泛型类型导出；
   - 不支持 `Unit` 作为参数类型（仅可作返回类型）；
   - 不支持 Local Mode 模态类型（`@local!` / `@local?`）跨越 Wasm/JS 边界。

## 类型映射

仓颉类型与生成的 TypeScript（`.d.mts`）/ JavaScript 运行时表示之间的对应关系如下：

| 仓颉类型 | TypeScript (`.d.mts`) / JS 表示 | 说明 |
|---|---|---|
| `Unit` | `void` | 仅可作为返回类型，不可作为参数类型 |
| `Bool` | `boolean` | 布尔值直接映射 |
| `Int8`、`Int16`、`Int32`、`UInt8`、`UInt16`、`UInt32`、`Float32`、`Float64` | `number` | 32 位及以下整数与浮点数均映射为 JS `number` |
| `Int64`、`UInt64` | `bigint` | 64 位整数映射为 JS `bigint` |
| `String` | `string` | UTF-8 编解码跨越线性内存边界 |
| `Array<UInt8>` / `Array<Byte>` | 入参：`Uint8Array \| ArrayBuffer`<br>返回：`Uint8Array` | 二进制字节数组零歧义编组 |
| `Option<T>` | `T \| null \| undefined` | `None` 与 `null` / `undefined` 对应 |
| `CPointer<T>` | `WasmPointer<"...">` | 带类型标签的线性内存指针封装 |
| `Future<T>` | `Promise<T>` | 仓颉异步 `Future` 与 JS `Promise` 映射 |
| `async: true` 函数/方法 | `Promise<T>` | 基于 WebAssembly JSPI 挂起/恢复桥接 |
| `class` / 有状态 `struct` | 句柄包装类（含 `.dispose()` / `.release()`） | 显式释放与 `FinalizationRegistry` 兜底回收 |
| 纯数据 `struct` | 普通 JS 对象（字段按值拷贝） | 跨边界按值序列化与重建 |
| `interface` | 对应 JS/TS 接口类型 | 支持句柄包装与多态方法调用 |
| `@JS foreign class` / `@JS foreign interface` | 宿主对象句柄类型 | 仓颉侧自动合成 `dispose(): Unit` 与 `~init()` |

## 编译产物、静态库合并与宿主适配器 API

### 生成产物与 `--wasm-js-asset`

编译 `--target=wasm32-js` 目标（输出前缀为 `<stem>`）时，编译器会自动产出以下文件与目录：

- `<stem>.wasm`：编译生成的 WebAssembly 二进制模块；
- `<stem>.mjs`：ES Module 宿主适配脚本，包含 Wasm 实例化、导入解析与导出包装；
- `<stem>.d.mts`：与 `<stem>.mjs` 一一对应的 TypeScript 类型声明文件；
- `<stem>.wasm.wasm-js-exports`：导出符号元数据文件；
- `<stem>.providers/`：收集到的宿主 JS 模块与静态资源目录。

若仓颉源码通过 `@JS[module: "./host.mjs", ...]` 引用了相对路径的宿主 JS 文件，或需要随模块携带额外资源，可通过 `--wasm-js-asset <file>`（可重复指定）显式声明，编译器会将其收集至 `<stem>.providers/` 中。

### 静态库（`staticlib`）自动合并

当使用 `--target=wasm32-js --output-type=staticlib` 编译库包时，除生成 `.a` 静态库外，编译器还会伴随生成 `.a.wasm-js-exports` 与 `.a.providers/`。下游工程在链接该静态库生成最终 `.wasm` 模块时，驱动会自动合并所有上游静态库的导出元数据与 provider 资源，最终产出的 `<stem>.mjs` 与 `<stem>.d.mts` 将包含完整的传递导出绑定。

### 宿主 JS 适配器 API、流式编译与打包器兼容

`v0.0.10` 的 `wasm32-js` 运行时直接从 `cj` 模块导入 `cj.read`、`cj.write`、`cj.clock_mono_ns` 和 `cj.random_fill` 等函数。生成的 `.mjs` 与浏览器 SDK 均实现这套宿主 ABI。`@JS` 用于声明业务代码调用的 JavaScript 接口，无需为运行时函数逐项声明 `@JS`。

升级时请用同一版 SDK 重新链接 `.wasm` 并生成配套的 `.mjs`。若自行实例化模块，可用 [`WebAssembly.Module.imports`](../compile_and_build/wasm32.md#2-编译并运行-wasm32-js-模块与进程内单元测试) 检查导入表。新产物不导入 `wasi_snapshot_preview1`。用浏览器 SDK 的 `runWasmProgram` 运行旧版 WASI 模块时，需自行提供 `imports.wasi_snapshot_preview1`。

生成的 `<stem>.mjs` 模块对外暴露以下标准辅助接口：

| 接口 | 说明 |
|---|---|
| `load(input?)` | 加载并实例化 `.wasm` 模块（支持不传参默认定位、`URL` / 路径字符串、`Response` / `Promise<Response>`、`WebAssembly.Module`、`ArrayBuffer` 或任意 `ArrayBufferView` 子视图，以及传入 `{ module, args, env, imports, initial, maximum }` 配置对象），返回包含所有导出绑定与辅助方法的模块实例。 |
| `run(options?)` | 面向包含 `main()` 的可执行模块，初始化并运行程序入口，返回退出码。 |
| `init(input?)` | 面向库模块（`dylib`），初始化默认/顶层导出的模块实例。 |
| `dispose()` / `[Symbol.dispose]()` | 释放模块实例关联的运行时、Worker 池与句柄表资源，兼容 JavaScript 显式资源管理（`using`）。 |
| `getWasmMemory()` | 返回底层 `WebAssembly.Memory` 实例。 |
| `byteView()` | 返回覆盖当前线性内存的 `Uint8Array` 视图。 |
| `allocateByteView(size)` | 在 Wasm 线性内存中分配指定字节数的缓冲区并返回对应的 `Uint8Array` 视图。 |

适配器在浏览器与现代前端构建工具链（Vite、Webpack、Rollup 等）下具备开箱即用的加载与并发保障：

- **浏览器 `compileStreaming` 与单次请求回退**：未显式传入二进制时，适配器通过 `new URL("./<stem>.wasm", import.meta.url)` 定位产物；当通过 `fetch` 或传入 `Content-Type: application/wasm` 的 `Response` 加载时，优先在克隆响应上调用 `WebAssembly.compileStreaming` 流式编译，若宿主环境拒绝流式编译则自动回退至 `arrayBuffer()` 缓冲编译而无需二次发起网络请求，并兼容跨窗口/iframe（cross-realm）传入的输入对象。
- **前端打包器友好导入**：随包收集的相对路径 `./...` provider 模块会生成静态字面量 `() => import("./...")` 加载闭包，便于打包器分析依赖图；Node.js 专属内置模块（`node:fs/promises`、`node:path`、`node:worker_threads`、`node:url`）与外部宿主说明符则通过带 `/* webpackIgnore: true */ /* @vite-ignore */` 标记的动态导入按需加载，避免浏览器打包阶段报错。
- **显式 `--wasm-jspi` 与多栈并发 JSPI（`--wasm-stack-switching`）**：
  - 当声明中使用了 `async: true` 或编译时显式传入 `--wasm-jspi` 时，适配器会在初始化阶段校验 `WebAssembly.Suspending` 与 `WebAssembly.promising`，使用 `WebAssembly.promising` 包装模块初始化与入口调用；在浏览器主线程配合 `--wasm-threads` 使用时，还会自动把阻塞式 Worker `join` 切换为基于带标签完成通知的 `WebAssembly.Suspending` 异步等待。
  - 默认 JSPI 模式在单一线程栈上运行并拦截重叠挂起；如需允许多个异步导出在挂起等待宿主 `Promise` 期间并发交错执行或重入，可在编译时启用实验性选项 `--experimental --wasm-stack-switching`（同时激活 `@When[wasm_stack_switching]`），由编译器自动沿跨包与间接调用链克隆传递纤程 owner，并在运行时为每次挂起调用隔离带栈边界检查的独立 1 MiB 线性纤程栈（详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)）。

### 在浏览器内直接编译并调用 `@JSExport`（`cjc-browser-sdk.mjs`）

除在本地命令行运行 `cjc --target=wasm32-js` 外，`v0.0.10` 提供的纯 ESM 浏览器编译器 SDK（`cjcj-v0.0.10-wasm32-js-browser-sdk.tar.gz`）还支持在浏览器内存中直接编译包含 `@JSExport` 的仓颉源码并通过 `calls` 参数立即调用导出函数或构造导出类（完整双模式配置、`playground.html` 与特性探测 API 见 [浏览器端 Wasm 编译器 SDK](../compile_and_build/wasm32.md#浏览器端-wasm-编译器-sdkwasm32-js-browser-compiler-sdk)）：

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

const out = await compiler.compileAndRun(
    `
    @JSExport
    public func add(a: Int64, b: Int64): Int64 {
        return a + b
    }
    `,
    {
        outputType: "dylib",
        optLevel: "O2",
        calls: [{ fn: "add", args: [19n, 23n] }],
    }
);
console.log(out.results[0]); // 42n
```

## 完整示例

下面的示例演示如何在同一模块中结合 `@JS` 同步/异步导入、`@JSExport` 类导出、JSPI `async: true` 导出以及 `Future<Int32>` 返回值，并通过 Node.js 运行。

### 1. 宿主 JS 模块（`host.mjs`）

```javascript
// host.mjs
export function logFromHost(msg) {
    console.log(`[host] ${msg}`);
}

export async function fetchFactor(base) {
    return base * 10;
}
```

### 2. 仓颉模块（`counter.cj`）

```cangjie
// counter.cj
@JS[module: "./host.mjs", name: "logFromHost"]
foreign func hostLog(msg: String): Unit

@JS[module: "./host.mjs", name: "fetchFactor", async: true]
foreign func fetchFactor(base: Int32): Int32

@JSExport
public class Counter {
    private var value: Int32

    public init(initial: Int32) {
        this.value = initial
    }

    public func add(delta: Int32): Int32 {
        value += delta
        hostLog("counter=${value}")
        return value
    }

    @JSExport[ignore]
    public func internalReset(): Unit {
        value = 0
    }
}

@JSExport[async: true]
public func computeWithHost(base: Int32): Int32 {
    let factor = fetchFactor(base)
    return factor + 1
}

@JSExport
public func computeAsync(x: Int32): Future<Int32> {
    return spawn { x * 2 }
}
```

### 3. 编译为 `wasm32-js` 动态模块

使用 `--target=wasm32-js --output-type=dylib` 并通过 `--wasm-js-asset` 携带 `host.mjs`：

```bash
cjc --target=wasm32-js --output-type=dylib -O2 \
    --wasm-js-asset host.mjs \
    counter.cj -o counter.wasm
```

编译完成后将生成 `counter.wasm`、`counter.mjs`、`counter.d.mts`、`counter.wasm.wasm-js-exports` 与 `counter.providers/`。

### 4. 在 Node.js 中调用

编写调用脚本 `app.mjs`：

```javascript
// app.mjs
import { load } from "./counter.mjs";

const mod = await load();
try {
    const counter = new mod.Counter(5);
    try {
        console.log("add =>", counter.add(3));
    } finally {
        counter.dispose();
    }

    console.log("computeWithHost =>", await mod.computeWithHost(4));
    console.log("computeAsync =>", await mod.computeAsync(21));
} finally {
    mod.dispose();
}
```

由于示例中使用了 `async: true` 的 JSPI 挂起/恢复能力，在 Node.js 中运行时需开启 JSPI 标志：

```bash
node --experimental-wasm-jspi app.mjs
```

更多关于 Wasm32 工具链安装、GC 调优、多线程与 `std` / `stdx` 支持矩阵的内容，请参见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)。
