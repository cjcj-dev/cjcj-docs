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

以下上下文关键字仅在启用特定语言特性并位于对应语法上下文时作为修饰符关键字识别；在其他位置或未启用该特性时仍可作为普通标识符使用：

| 上下文关键字 | 生效条件与位置 |
|---|---|
| `demode` | 启用 `--enable-local-mode` 且后接声明关键字或修饰符时，作为成员变量修饰符识别（参见[局部内存管理（Local Mode）](../local_mode/local_mode.md)）。 |
| `exclave` | 启用 `--enable-local-mode` 且后接声明关键字或修饰符（以及 `exclave { ... }` 表达式）时作为关键字识别（参见[局部内存管理（Local Mode）](../local_mode/local_mode.md)）。 |
| `asm` | 在表达式位置后接 `!(`（即 `asm!(...)`）时按内联汇编表达式解析；在其他位置仍可作为普通标识符（参见[仓颉-C 互操作](../FFI/cangjie-c.md#内联汇编asm-与-global_asm)）。 |
| `global_asm` | 在顶层声明位置后接 `!(`（即 `global_asm!(...)`）时按模块级内联汇编声明解析；在其他位置仍可作为普通标识符（参见[仓颉-C 互操作](../FFI/cangjie-c.md#内联汇编asm-与-global_asm)）。 |
