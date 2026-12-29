# 关键字

关键字是不能作为标识符使用的特殊字符串，仓颉语言的关键字如下表所示：

| 关键字          | 关键字        | 关键字       |
|--------------|------------|-----------|
| as           | abstract   | break     |
| Bool         | case       | catch     |
| class        | const      | continue  |
| Rune         | do         | else      |
| enum         | extend     | for       |
| func         | false      | finally   |
| foreign      | Float16    | Float32   |
| Float64      | if         | in        |
| is           | init       | import    |
| interface    | Int8       | Int16     |
| Int32        | Int64      | IntNative |
| let          | mut        | main      |
| macro        | match      | Nothing   |
| open         | operator   | override  |
| prop         | public     | package   |
| private      | protected  | quote     |
| redef        | return     | spawn     |
| super        | static     | struct    |
| synchronized | try        | this      |
| true         | type       | throw     |
| This         | unsafe     | Unit      |
| UInt8        | UInt16     | UInt32    |
| UInt64       | UIntNative | var       |
| VArray       | where      | while     |

## 上下文关键字

上下文关键字仅在下表列出的条件和语法位置下具有特殊含义，在其他情况下仍可作为普通标识符使用。

| 上下文关键字 | 生效条件与位置 |
|---|---|
| `demode` | 启用 `--enable-local-mode` 且后接声明关键字或修饰符时，作为实例成员变量修饰符识别（参见[局部内存管理（Local Mode）](../local_mode/local_mode.md)）。 |
| `exclave` | 启用 `--enable-local-mode` 后，可用于修饰 `func` 或 `init` 声明，也可用于 `exclave { ... }` 表达式（参见[局部内存管理（Local Mode）](../local_mode/local_mode.md)）。 |
| `asm` | 在表达式位置，`asm(...)` 表示内联汇编表达式，须在 `unsafe` 上下文中使用（参见[仓颉-C 互操作](../FFI/cangjie-c.md#内联汇编asm-与-globalasm)）。 |
| `globalAsm` | 在包顶层，`globalAsm(...)` 表示模块级汇编声明（参见[仓颉-C 互操作](../FFI/cangjie-c.md#内联汇编asm-与-globalasm)）。 |
