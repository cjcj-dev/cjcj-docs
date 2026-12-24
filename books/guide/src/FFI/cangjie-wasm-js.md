# 仓颉-JavaScript（Wasm）互操作

面向浏览器与 Node.js 等 JavaScript 宿主环境，仓颉在 `wasm32-js` 目标下内置 `@JS` 与 `@JSExport` 注解，提供从 JavaScript 导入函数/类型/变量以及向 JavaScript 导出仓颉声明的双向互操作能力，并自动生成 ES Module 适配脚本（`.mjs`）与 TypeScript 类型声明（`.d.mts`）。

## 目标激活与标识符隔离

内置的 `@JS` 与 `@JSExport` 注解仅在目标平台为 `--target=wasm32-js` 或 `--target=wasm32-unknown-js` 时激活。

- 在原生目标（Linux、macOS、Windows、Android、iOS、OpenHarmony）以及 `--target=wasm32-wasi` 目标下，`JS` 与 `JSExport` 保持为普通标识符或用户自定义宏名，不会与已有代码或宏定义产生命名冲突。
- 跨平台项目中可配合条件编译 `@When[wasm32_js]`（参见[条件编译](../compile_and_build/conditional_compilation.md)）隔离 Wasm/JS 互操作代码。

## 从 JavaScript 导入：`@JS`

使用 `@JS[...]` 修饰 `foreign` 声明，可将 JavaScript 模块中的函数、类、接口或变量导入到仓颉代码中。

### 语法与选项

`@JS` 必须采用方括号参数形式 `@JS[...]`：

- 不允许使用圆括号 `@JS(...)`；
- 不允许空参数列表 `@JS[]`；
- 选项中的字符串字面量不允许包含字符串插值（`${...}`）。

支持的选项如下：

| 选项 | 是否必填 | 说明 |
|---|---|---|
| `module: "..."` | 必填 | 指定目标 JS 模块说明符。支持包根目录内的相对路径（如 `"./host.mjs"`）以及宿主模块说明符（如 `"node:fs"`）。拒绝 `file:`、`data:`、`javascript:` 协议以及包含 `..` 越界路径的说明符。 |
| `name: "..."` 或位置字符串 | 可选 | 指定 JS 模块侧的导出名称（例如 `@JS[module: "./host.mjs", name: "nowMs"]` 或 `@JS["nowMs", module: "./host.mjs"]`）。省略时默认与仓颉声明同名。 |
| `async: true\|false` | 可选 | 默认 `false`。设为 `true` 时通过 WebAssembly JSPI（`WebAssembly.Suspending`）桥接返回 `Promise` 的异步 JS 函数或方法，仅允许用于函数与方法声明。 |

> **说明：**
>
> `global`、`property`、`getter`、`setter` 关键字目前仅在语法解析层保留，尚未在语义分析与代码生成阶段降级实现。

### 放置规则与调用语义

`@JS` 仅允许修饰以下顶层外部声明：

- `foreign func`
- `foreign class`
- `foreign interface`
- `foreign let`
- `foreign var`

具体约束如下：

1. **不允许块形式与枚举**：不支持 `@JS foreign { ... }` 块，也不支持 `foreign enum`。
2. **外部变量声明**：`foreign let` 与 `foreign var` 必须显式标注非 `Unit` 的标量类型，且不能包含初始化表达式。对应的 JS 模块侧对于 `foreign let` 导出普通值，对于 `foreign var` 导出包含 `{ get(), set(v) }` 的访问器对象。
3. **参数形式**：`@JS foreign` 函数与方法仅支持固定位置参数，不支持命名参数、默认参数或变长参数。
4. **无需 `unsafe`**：调用 `@JS foreign` 函数、方法或访问外部变量不需要 `unsafe` 块包裹。
5. **宿主句柄生命周期**：`@JS foreign class` 与 `@JS foreign interface` 会在仓颉侧自动合成 `dispose(): Unit` 方法与 `~init()` 终结器。调用方可通过 `dispose()` 主动释放底层 JS 宿主句柄；若未显式释放，对象在仓颉 GC 回收时也会由 `~init()` 清理句柄。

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

### 宿主 JS 适配器 API

生成的 `<stem>.mjs` 模块对外暴露以下标准辅助接口：

| 接口 | 说明 |
|---|---|
| `load(input?)` | 加载并实例化 `.wasm` 模块（可选传入自定义二进制、`Response` 或路径/URL），返回包含所有导出绑定与辅助方法的模块实例。 |
| `run(options?)` | 面向包含 `main()` 的可执行模块，初始化并运行程序入口。 |
| `init(input?)` | 初始化默认/顶层导出的模块实例。 |
| `dispose()` / `[Symbol.dispose]()` | 释放模块实例关联的运行时与句柄表资源，兼容 JavaScript 显式资源管理（`using`）。 |
| `getWasmMemory()` | 返回底层 `WebAssembly.Memory` 实例。 |
| `byteView()` | 返回覆盖当前线性内存的 `Uint8Array` 视图。 |
| `allocateByteView(size)` | 在 Wasm 线性内存中分配指定字节数的缓冲区并返回对应的 `Uint8Array` 视图。 |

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
