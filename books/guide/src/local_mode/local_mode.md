# 局部内存管理（Local Mode）

解析文件时，程序往往只需要返回解析结果，读取文件用的缓冲区在函数返回后就可以释放。**Local Mode** 让开发者通过类型标注约束这类临时对象的生命周期。编译器检查对象是否会逃逸，运行时可将对象分配在局部区域（local region）中，在区域结束时统一回收。

Local Mode 是实验性特性。上游模态类型规范允许组合 `local`、`unique`、`immutable` 等多个模式轴，当前编译器仅支持 `local` 轴。

## 开启方式

Local Mode 默认关闭，编译时需同时传入 `--experimental` 和 `--enable-local-mode`。

```bash
cjc --experimental --enable-local-mode main.cj -o main
```

使用 `cjpm` 构建项目时，可在 `cjpm.toml` 中配置以下选项。

```toml
[package]
compile-option = "--experimental --enable-local-mode"
```

`compile-option` 仅对当前模块生效。若依赖模块也使用 Local Mode 语法，可在各模块中分别开启，或在入口模块使用 `override-compile-option` 统一开启。启用后，`exclave` 和 `demode` 在相应语法位置作为[上下文关键字](../Appendix/keyword.md#上下文关键字)解析。

> **平台与选项约束**
>
> - `--enable-local-mode` 支持所有原生目标，包括交叉编译到 OpenHarmony（`*-ohos`）。以 OHOS 为宿主平台的编译器目前不提供此选项。
> - 只有 [Wasm32](../compile_and_build/wasm32.md)（`wasm32-*`）目标不支持局部区域分配。若同时指定 `--cfg "local_mode_api=on"`，编译器在检查选项时即报错。否则，编译器在生成代码时遇到需要局部区域支持的操作才报错。
> - 此选项仅适用于 CJNATIVE 后端，不支持解释执行，也不可与 `--incremental-compile`、`-d`、`--common-part-chir`、`--emit-chir` 同时使用。

编译库时，可用 `--cfg "local_mode_api=on"` 或 `--cfg "local_mode_api=off"` 控制条件编译。使用下文的 `Copyable` 接口和 `Array` 的局部模式重载前，请确认 SDK 中的标准库提供这些 API。OpenHarmony 版标准库目前不提供这些实验性接口。

---

## 三态模式与子类型关系

在允许使用模态类型的位置，可在数据类型 `T` 后附加 `@ m`。`@` 与模式记号之间允许空白，例如 `T @ local!` 和 `T @local!` 均合法。模式记号内部不能插入空白。

| 写法 | 名称 | 含义 |
|---|---|---|
| `T @ ~local` | 非 local（默认） | 值的生命周期不受局部区域约束，可以保存到全局变量。省略模式标注时默认为 `@ ~local`。 |
| `T @ local!` | 确定 local | 值的生命周期受当前函数或调用者的局部区域约束，不能逃逸到所属区域之外。 |
| `T @ local?` | 可能 local | 值可能来自局部区域，也可能是普通值。通过该引用使用值时，仍须遵守防止逃逸的限制。 |

### 子类型格（Mode Lattice）

```text
           T @ local?
            /      \
           /        \
    T @ ~local     T @ local!
```

`T @ ~local` 和 `T @ local!` 都是 `T @ local?` 的子类型，二者互不为子类型。对于未实现 `Copyable` 的类型，不能在 `~local` 和 `local!` 之间直接转换，也不能把 `local?` 收窄为 `local!` 或 `~local`。

---

## 模式标注的位置与基本示例

局部变量、函数参数、返回类型和属性都可以标注模式。全局变量和静态成员变量只能使用 `~local`。下面的 `sumLocal` 只读取数组，参数使用 `@ local?`，因此两种数组都可以传入。

```cangjie
func sumLocal(nums: Array<Int64> @ local?): Int64 {
    var total = 0
    for (n in nums) {
        total += n
    }
    total
}

main() {
    let buf: Array<Int64> @ local! = [10, 20, 30, 40]
    let normal: Array<Int64> = [1, 2, 3]
    println(sumLocal(buf))    // 100
    println(sumLocal(normal)) // 6
}
```

表达式后缀 `@ m` 只用于 `class` 或 `struct` 的构造调用，如 `C(args) @ local!`，用来选择 `this` 模式匹配的构造函数。数组、字符串等字面量不能加这个后缀。字面量的模式由上下文推断，可以像上例一样在变量类型上标注。

```cangjie
main() {
    let arr = Array<Int64>(1024, repeat: 0) @ local!
    println(arr.size) // 1024
}
```

### 通过 `local?` 引用写入数据

`local?` 引用可能指向生命周期更长的对象。若允许通过该引用写入局部对象，局部区域结束后，其他引用仍可能访问已释放的对象。

- 不能给类型为 `T @ local?` 的字段赋值，也不能通过 `Array<T> @ local?` 或 `VArray<T, $N> @ local?` 的下标写入元素，即使右侧也是 `T @ local?`。若 `T` 实现了 `Copyable`，则不受此限制。
- 字段赋值有一个例外。在 `init(this @ local?)` 或 `~init(this @ local?)` 中，可以直接给 `this` 的字段赋值。此例外不适用于其中嵌套的 Lambda 表达式、局部函数或 `spawn` 块。

---

## `Copyable` 接口与按值复制

标准库 `std.core` 定义了空接口 `Copyable`。实现该接口的类型可以在三种模式间按值转换，因为复制值不会保留对原局部区域的引用。

以下类型自动实现 `Copyable`。

- 所有基本数值类型以及 `Rune`、`Bool`、`Unit`、`Nothing`。
- 所有实现 `CType` 的类型。
- 所有元素均实现 `Copyable` 的元组，以及元素类型实现 `Copyable` 的 `VArray<T, $N>`。

自定义 `struct` 的所有实例成员变量都实现 `Copyable` 时，可以在类型声明或 `extend` 中显式实现该接口。`class` 和 `enum` 不能实现 `Copyable`。`Copyable` 只能用作父接口或泛型上界，不能直接用作变量或参数的类型。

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
    p
}

main() {
    let p: Point @ local? = Point(3, 4)
    println(extract(p).x) // 3
}
```

若一个类型同时实现了 `Copyable` 和另一个接口，返回类型为该接口的函数可以直接返回这种值。下例将 `Int64` 装箱为 `ToString @ ~local`，无需先赋给 `@ ~local` 变量，也无需显式使用 `exclave`。若返回类型是 `@ local!` 或 `@ local?` 的接口或 `Option`，编译器会在调用者的区域中完成所需的隐式装箱或包装。

```cangjie
func box(n: Int64 @ local?): ToString @ ~local {
    n
}

main() {
    let n: Int64 @ local! = 42
    println(box(n).toString()) // 42
}
```

---

## `demode` 成员变量与普通引用

实例成员变量声明只写数据类型，不能附加模式标注。默认情况下，字段继承所属实例的模式。例如，若 `node` 是 `Node @ local!`，其字符串字段 `node.label` 的类型就是 `String @ local!`。

局部对象需要保存全局配置等普通引用时，可以用 `demode` 修饰字段。该字段在初始化、读取和赋值时始终使用 `@ ~local`，不能写入非 `Copyable` 的 `@ local!` 或 `@ local?` 值。

```cangjie
let globalTag: String = "release"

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
    ctx.tag // 读取 demode 字段得到 String @ ~local
}

main() {
    println(readTag()) // release
}
```

**泛型类型实参不能是模态类型**，即使是 `@ ~local` 也不能直接标在类型实参上。元组和 `VArray` 的元素类型同样只能写数据类型。

若数组需要在局部区域分配，同时保留对普通对象的引用，可以定义包装类型 `Demode<T>`，使用 `Array<Demode<T>> @ local!`。下例中，数组和包装值都受局部区域约束，而 `content` 保持 `String @ ~local`，因此可以直接返回。

```cangjie
struct Demode<T> {
    demode var content: T

    init(this @ local!, x: T @ ~local) {
        exclave { this.content = x }
    }
}

func readTag(tag: String): String {
    let tags: Array<Demode<String>> @ local! = [Demode<String>(tag) @ local!]
    tags[0].content
}

main() {
    println(readTag("example")) // example
}
```

---

## 内部与外部 `local!`

函数进入时会创建局部区域，退出前会释放该区域。对非 `Copyable` 的 `local!` 值，仅看模式还不能判断能否赋值，还要看值属于哪个区域。在 `exclave` 外，规范区分以下两种来源。

| 来源 | 所属区域 | 示例 |
|---|---|---|
| 内部（internal） | 当前函数 | 当前函数构造的 `local!` 对象、调用其他函数得到的 `local!` 结果 |
| 外部（external） | 调用者 | `local!` 参数（包括 `this`、`super`）及从中逐层访问的 `local!` 字段、元组元素和 `VArray` 元素 |

在 `local!` 变量之间赋值时，左右两侧必须同为内部值或同为外部值。外部值也不能直接传给下一次调用的 `local!` 形参。下例中，`p` 属于调用者，局部变量 `s` 要求内部值，所以初始化失败。

```cangjie
func inspect(p: String @ local!) {
    let s: String @ local! = p // 编译错误，p 是外部 local! 值
    println(s.size)
}

main() {
    let text: String @ local! = "hello"
    inspect(text)
}
```

只需读取 `p` 时，可以声明 `let s: String @ local? = p`。若要给外部 `local!` 变量、字段或 `VArray` 元素赋值，右侧也必须是外部 `local!` 值。写入目标为接口类型时，右侧类型还必须是 `class` 或 `interface`，以免把当前区域中新装箱的对象留给调用者。

### 在 `exclave` 外返回值

在符合函数返回类型的前提下，可以直接返回以下值。

- `@ ~local` 值或实现了 `Copyable` 的值。
- 外部 `@ local!` 值。例如，返回类型为 `String @ local!` 时，可以直接 `return p`，因为参数 `p` 原本就属于调用者。
- `@ local?` 的参数、`this`，或从参数、`this`、`super` 逐层访问得到的 `@ local?` 字段、元组元素或 `VArray` 元素。仅给局部变量标注 `@ local?` 并不能使它满足返回条件。

按规范，匹配外部 `local!` 值时，模式绑定的变量为 `local?`。若 `if`、`match` 或 `try` 表达式有任一结果分支以外部值结束，整个表达式的结果也为 `local?`。对外部值 `e` 执行 `e as T` 得到 `Option<T> @ local?`。

---

## `exclave` 与调用者的局部区域

要返回新建的局部对象，或将新建对象写入调用者的 `local!` 参数，可以使用 `exclave { ... }`。进入该块时，当前函数的局部区域立即结束。块内的局部对象分配在调用者的区域中，所有 `local!` 值（包括原先的外部值）都按内部值处理。

块执行到末尾时，函数直接将最后一个表达式的值返回给调用者。该值必须符合函数的返回类型。`exclave` 表达式本身的类型是 `Nothing`。当整个函数体只有一个 `exclave` 块时，可以简写成 `exclave func`。构造函数同样可以简写成 `exclave init`。

```cangjie
func makeSquares(n: Int64): Array<Int64> @ local! {
    exclave {
        Array<Int64>(n, { i => i * i }) @ local!
    }
}

exclave func setFirst(paths: Array<String> @ local!, value: String @ local!): Unit {
    paths[0] = value
}

main() {
    let squares = makeSquares(4)
    println(squares[3]) // 9
    let paths: Array<String> @ local! = ["old"]
    setFirst(paths, "home")
    println(paths[0].size) // 4
}
```

### 使用条件与限制

`exclave` 关联到最内层的函数体，包括 Lambda 表达式和属性的 `get`、`set`。能否使用它取决于函数或构造函数的声明。

| 声明 | 至少满足下列条件之一 |
|---|---|
| 函数 | 返回类型未实现 `Copyable` 且模式为 `local!` 或 `local?`，或者至少有一个未实现 `Copyable` 的 `local!` 参数（包括 `this`）。 |
| 构造函数 | `this` 的模式为 `local!` 或 `local?`，或者至少有一个未实现 `Copyable` 的 `local!` 参数。 |

- 块内可以访问参数、`@ ~local` 值和 `Copyable` 值。不能引用当前函数在块外声明的非 `Copyable` 的 `local!` 或 `local?` 局部变量和局部函数。
- 同一函数的 `exclave` 块不能嵌套。块内的 `break` 和 `continue` 只能作用于同一块内的循环。
- `main`、`static init`、`~init` 和 `spawn` 的主体不能使用 `exclave`。也不能在 `try`、`catch` 或 `synchronized` 块中使用所属函数的 `exclave`。规范未禁止在 `finally` 中使用，但当前编译器也会拒绝这种写法。

---

## 实例成员与 `this` 的模式

实例成员函数和 `init` 构造函数可以在参数列表首位写 `this @ m`，省略时默认为 `this @ ~local`。调用时无需额外传入 `this`。

- 调用实例成员函数时，接收者的模式必须是声明的 `this` 模式的子模式（含相同模式）。例如，`this @ local?` 可以接受三种模式的实例。
- 成员函数可以仅按 `this` 模式重载。编译器在可用的候选函数中优先选择 `this` 模式与接收者完全匹配的版本，再比较其他参数的类型。
- 覆盖实例成员函数时，`this` 模式必须与被覆盖的函数完全一致。实例属性的 `get` 和 `set` 使用属性的模式作为 `this` 模式，覆盖属性时也必须保持模式一致。

### 构造函数与终结器

`init` 的 `this` 模式决定所构造实例的模式。构造函数也可以仅按 `this` 模式重载。`init(this @ local!)` 和 `init(this @ local?)` 都必须在 `exclave` 中执行构造逻辑。可以把修饰符 `exclave` 写在 `init` 前，也可以像下面的第二个构造函数一样，将一个显式的 `exclave { ... }` 块作为整个函数体。

```cangjie
class Buffer {
    var data: Array<Byte>

    exclave init(this @ local!, size: Int64) {
        this.data = Array<Byte>(size, repeat: 0) @ local!
    }

    init(this @ local?, data: Array<Byte> @ local?) {
        exclave { this.data = data }
    }
}

main() {
    let buf = Buffer(8) @ local!
    let view = Buffer(buf.data) @ local?
    println(view.data.size) // 8
}
```

若通过 `this(...)` 或 `super(...)` 调用其他构造函数，双方的 `this` 模式必须相同。在上述两种构造函数中，该调用必须是 `exclave` 块内的第一个表达式。主构造函数不能标注 `this` 模式，按 `this @ ~local` 处理。

非 `open` 类的[终结器](../class_and_interface/class.md#class-终结器) `~init(this @ m)` 要处理该类的所有实例，因此 `m` 必须是每个 `init` 的 `this` 模式的超模式（含相同模式）。省略时默认为 `~local`。若类同时提供 `~local` 和 `local!` 构造函数，终结器必须声明为 `~init(this @ local?)`。

---

## 闭包捕获与其他限制

函数对象不能具有 `@ local!` 模式。闭包不能直接捕获非 `Copyable` 的 `@ local!` 变量，即使闭包只在当前函数内调用。可以先声明一个 `@ local?` 别名，再由 `@ local?` 闭包捕获它。下例中，函数类型最外层的 `@ local?` 描述闭包本身。

```cangjie
main() {
    let buf: Array<Int64> @ local! = [10, 20, 30]
    let alias: Array<Int64> @ local? = buf
    let count: (() -> Int64) @ local? = { => alias.size }
    println(count()) // 3
}
```

- 只捕获 `@ ~local` 或 `Copyable` 值时，闭包可以使用 `@ ~local`。捕获非 `Copyable` 的 `@ local?` 变量时，闭包必须是 `@ local?`。在闭包内给这种被捕获的变量重新赋值时，右侧必须是 `@ ~local`。
- 上游规范允许在嵌套函数的 `func` 前写 `@ local?` 或 `@ ~local`。当前编译器尚不支持这种标注，需要捕获非 `Copyable` 的 `@ local?` 值时可使用上例的 Lambda 表达式。
- `spawn` 的主体不能捕获非 `Copyable` 的 `@ local!` 或 `@ local?` 变量，返回值必须是 `@ ~local`。
- `throw e` 和 `perform e` 中的 `e` 必须是 `@ ~local`。`@C` 函数和宏的参数与返回值也只能使用 `@ ~local`。

---

## 工程建议

> 当前编译器尚未完整检查外部 `local!` 值的接口赋值、类型转换和终结器模式等规则。即使编译通过，也应按上述规范检查这些用法。

- 对于解析缓冲区、临时数组等短期使用的对象，可先测量热点函数的分配量和内存峰值，再决定是否使用 Local Mode。
- 只需读取参数的工具函数可优先使用 `@ local?`，方便调用者传入普通值或局部值。
- 当前[纯仓颉运行时](../concurrency/zgc_runtime.md)中，进程内所有局部区域共享 **256 MiB** 的默认内存预算，暂不支持通过环境变量调整。处理大批量数据时，可分批调用函数，让每批临时对象随函数返回而释放。
- 跨包使用时应保持 SDK 版本一致，并确认 `cjfmt`、`cjlint` 和语言服务器等工具支持所用的实验性语法。
