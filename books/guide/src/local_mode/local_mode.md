# 局部内存管理（Local Mode）

**Local Mode（模态类型 / 局部模式）** 是仓颉语言中用于静态约束对象生命周期的实验性特性。在默认情况下，仓颉的堆对象由垃圾回收器（参见 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md)）管理；而在解析、字符串拼接、临时容器构建等高频短生命周期场景中，通过 Local Mode 向编译器声明「对象不会逃逸出当前函数（或调用者）」，运行时即可将其分配在函数专属的 **local region** 中，函数返回时整块一次性释放，从而显著降低 GC 分配率与内存峰值。

> **平台与选项约束**
>
> Local Mode 通过 `--experimental --enable-local-mode` 开启，适用于除 OpenHarmony（OHOS）与 Wasm32 之外的原生目标（Linux x64 / aarch64、macOS Apple Silicon / Intel、Windows x64 及 Android / iOS 原生目标）。
>
> 以下目标与编译选项组合会由编译器显式拒绝：`--incremental-compile`、`-d`、`--common-part-chir`、`--emit-chir`，以及 OpenHarmony（`*-ohos`）与 Wasm32（`wasm32-wasi` / `wasm32-wasip2` / `wasm32-wasip3` / `wasm32-js`，参见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)）目标。

---

## 开启方式

Local Mode 默认关闭，需在编译时同时传入 `--experimental` 与 `--enable-local-mode`：

```bash
cjc --experimental --enable-local-mode main.cj -o main
```

使用 `cjpm` 构建项目时，可在 `cjpm.toml` 中配置：

```toml
[package]
compile-option = "--experimental --enable-local-mode"
```

- `compile-option` 仅对当前模块生效；若依赖模块也使用 Local Mode 语法，需在其自身的 `cjpm.toml` 中开启，或在入口模块使用 `override-compile-option` 统一开启。
- 若库代码需要按条件暴露或关闭面向 Local Mode 的重载接口，可通过条件编译选项 `--cfg "local_mode_api=on"` 与 `--cfg "local_mode_api=off"` 进行控制。
- 未开启 Local Mode 时，`exclave` 与 `demode` 仍作为普通标识符保留，不会破坏既有代码；开启 `--enable-local-mode` 后，二者在紧邻声明关键字或修饰符时作为上下文修饰符关键字解析（参见[关键字](../Appendix/keyword.md)）。
- `--enable-local-mode` 不可与 `--incremental-compile`、`-d`、`--common-part-chir`、`--emit-chir` 同时使用，也不支持 OpenHarmony 与 Wasm32 目标。

---

## 三态模式与子类型关系

在任意类型 `T` 后附加 `@ <mode>` 即构成**模态类型（Modal Type）**。`@` 与模式记号之间允许空白字符（例如 `T @ local!` 与 `T @local!` 均合法），但模式记号内部不允许插入空白（`local !`、`local ?`、`~ local` 均非法）。与 local 相关的模式共三种：

| 写法 | 名称 | 含义 |
|---|---|---|
| `T @ ~local` | 非 local（默认） | 普通 GC 堆对象，可自由保存至全局变量、对象字段、闭包或作为返回值逃逸。省略模式标注时默认等价于 `@ ~local`。 |
| `T @ local!` | 确定 local | 对象的生命周期严格限定在当前函数（或调用者）的 local region 中，**禁止逃逸**，函数返回时随 local region 一起释放。 |
| `T @ local?` | 可能 local | 值可能是 local，也可能是非 local；使用上按 local 规则受限，不能当作 `@ ~local` 逃逸。 |

### 子类型格（Mode Lattice）

```text
           T @ local?
            /      \
           /        \
    T @ ~local     T @ local!
```

- `T @ ~local <: T @ local?` 且 `T @ local! <: T @ local?`：声明为 `@ local?` 的参数或变量可以同时接受普通值与 local 值，非常适合编写同时兼容两种模式的只读/工具函数。
- `T @ ~local` 与 `T @ local!` **互不为子类型**：
  - 不能将 `@ local!` 赋给 `@ ~local`（防止失效引用逃逸出函数）；
  - 也不能直接将非 `Copyable` 的 `@ ~local` 赋给 `@ local!`（因为程序允许向 `@ local!` 对象的字段写入其他同区域 local 对象）。

---

## 模式标注的位置与基本示例

模式可以标注在变量类型、函数参数、返回类型、成员函数/构造函数的 `this` 接收者、属性以及对象构造表达式处：

```cangjie
func sumLocal(nums: Array<Int64> @ local?): Int64 {
    var total = 0
    for (n in nums) {
        total += n
    }
    total
}

main() {
    // 在当前函数的 local region 中分配数组
    let buf: Array<Int64> @ local! = [10, 20, 30, 40]
    let normal: Array<Int64> = [1, 2, 3]

    // @ local? 参数同时接受 @ local! 与 @ ~local
    println(sumLocal(buf))
    println(sumLocal(normal))
}
```

对于数组、结构体等容器的局部构造，可在构造表达式或字面量后附加 `@ local!`（或在变量类型处声明 `@ local!`）：

```cangjie
let arr = Array<Int64>(1024, repeat: 0) @ local!
```

---

## `Copyable` 接口：按值跨越模式边界

对不含任何堆引用的纯值类型而言，「对象是否逃逸」没有生命周期风险。标准库 `std.core` 定义了空接口 `Copyable` 来标识这类可按值安全复制跨越模式边界的类型。

以下类型**自动实现** `Copyable`：
- 所有数值类型、`Rune`、`Bool`、`Unit`、`Nothing`；
- 所有实现 `CType` 的类型（`CPointer<T>`、`@C struct` 等）；
- 所有元素均实现 `Copyable` 的元组类型，以及元素类型为 `Copyable` 的 `VArray<T, $N>`。

对于自定义 `struct`，只要其所有实例成员变量都实现了 `Copyable`，即可显式声明实现 `Copyable`（或在 `extend` 中实现）：

```cangjie
struct Point <: Copyable {
    var x: Int64
    var y: Int64
    init(x: Int64, y: Int64) {
        this.x = x
        this.y = y
    }
}

func extract(p: Point @ local?): Point {
    p // 合法：Point 实现了 Copyable，按值复制为 @ ~local
}
```

**注意事项**：
- `class` 与 `enum` **不能**实现 `Copyable`（即使其成员全为值类型）。
- `Copyable` 只能作为父接口或泛型上界约束（`where T <: Copyable`），不能直接作为变量或参数的类型。
- 在 `exclave` 之外，若要把 `Copyable` 的 `@ local!` / `@ local?` 值装箱为接口类型（如 `ToString`）返回，应先复制到普通 `@ ~local` 变量再返回。

---

## `demode` 成员变量：在 local 对象中持有普通引用

默认情况下，实例成员变量的模式与实例自身的模式一致：若 `node` 是 `Node @ local!`，则 `node.label` 的模式也是 `String @ local!`。

当一个 local 对象需要引用生命周期更长的普通堆对象（例如全局配置、只读缓存表）时，可以用 **`demode`** 修饰该成员变量：

- `demode` 成员变量的模式**始终固定为 `@ ~local`**，不受所属实例模式影响；
- 因此可以向其写入 `@ ~local` 值，读出的值也永远是 `@ ~local`，可以安全返回或保存；
- 相对地，不能将非 `Copyable` 的 `@ local!` 或 `@ local?` 值赋给 `demode` 成员。

```cangjie
var globalTag: String = "v0.0.5"

class TempContext {
    demode var tag: String
    var scratch: String

    exclave init(this @ local!, scratch: String @ local!) {
        this.tag = globalTag
        this.scratch = scratch
    }
}

func readTag(): String {
    let ctx = TempContext("ephemeral") @ local!
    ctx.tag // 合法：demode 字段始终为 String @ ~local
}
```

同理，在容器中也可以显式标注元素为 `@ ~local`，例如 `Array<String @ ~local> @ local!`：数组壳体本身分配在 local region 中，而内部元素仍是指向普通堆字符串的引用。

---

## `exclave`：向调用者的 local region 分配与返回

每个函数都拥有独立的 local region，并在函数返回时释放。这导致两个天然限制：
1. 函数无法直接返回在自身 local region 中创建的 `@ local!` 对象；
2. 函数无法将自身 local region 创建的对象写入调用者传入的 `@ local!` 参数（调用者的 region 活得更久）。

**`exclave`** 专门用于解决这一问题。执行 `exclave { ... }` 时：
1. 先释放当前函数自己的 local region；
2. 块内新创建的 local 对象改为分配到**调用者的 local region**；
3. 块执行完毕后直接将最后一个表达式的值返回给调用者（`exclave` 表达式自身类型为 `Nothing`）。

### `exclave` 块与 `exclave` 修饰符

```cangjie
// 方式一：使用 exclave { ... } 块返回 local 对象
func makeSquares(n: Int64): Array<Int64> @ local! {
    exclave {
        Array<Int64>(n, { i => i * i }) @ local!
    }
}

// 方式二：使用 exclave 修饰整个函数或构造函数
exclave func setFirst(paths: Array<String> @ local!, value: String @ local!): Unit {
    paths[0] = value
}

class Buffer {
    var data: Array<Byte>
    exclave init(this @ local!, size: Int64) {
        this.data = Array<Byte>(size, repeat: 0) @ local!
    }
}
```

- 声明了 `this @ local!` 或 `this @ local?` 的构造函数**必须**使用 `exclave` 修饰。
- `exclave` 块内不能再访问当前函数在进入 `exclave` 之前创建的局部变量（若其属于当前函数的 local region，已在进入 `exclave` 时释放），只能访问参数、`@ ~local` 值及 `Copyable` 值的副本。

---

## 常见误区与最佳实践

### 常见编译报错排查

| 典型错误场景 | 原因 | 正确做法 |
|---|---|---|
| 将 `@ local!` 存入全局变量或普通 `class` 字段 | local 对象会在函数返回时释放，禁止逃逸 | 改用 `@ ~local` 分配，或在调用链上层持有 |
| 直接把普通 `let s = "abc"` 写入 `Node @ local!` 的非 `demode` 字段 | `@ ~local` 不是 `@ local!` 的子类型 | 若字段意在引用普通对象，将其声明为 `demode var`；或以 `@ local!` 构造 |
| 在普通函数内直接 `return arr`（`arr: Array<Int64> @ local!`） | `arr` 位于被调函数自己的 local region | 将构造与返回放入 `exclave { ... }`，或给函数加上 `exclave` 修饰符 |
| 闭包捕获 `@ local!` 变量后返回该闭包 | 闭包可能比当前函数活得更久 | 限制闭包本身为 `@ local!` / `@ local?` 且不逃逸，或仅捕获 `Copyable` 值 |
| 在 `wasm32-wasi` 上启用 `--enable-local-mode` | 当前 Wasm32 后端不支持 local region 降级 | 移除 `--enable-local-mode` 或使用 `@When[arch != "wasm32"]` 隔离 |

### 运行时调优与工程建议

- **优先在热点路径使用**：对每次请求/每帧都会分配大量短命对象（如词法分析缓冲、临时切片、中间 AST/JSON 节点）的函数收益最大；对只执行一次的初始化逻辑不必强行标注。
- **公共 API 优先用 `@ local?`**：若工具函数只读取参数而不将其保存或返回，把参数标为 `T @ local?` 即可零成本同时服务 `@ ~local` 与 `@ local!` 调用方。
- **控制单次 local region 上限**：运行时可通过环境变量 `cjLocalRegionMaxSize` 调整 local region 容量上限（参见 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md#环境变量调优手册)），避免在深层递归或超大对象场景下过度占用局部区域内存。
- **注意工具兼容性**：由于 Local Mode 仍为实验特性，使用前建议确认目标工具（如 `cjfmt` / `cjlint` / `LSPServer`）版本对新语法的解析支持，且跨包使用时保持 SDK 版本一致。
