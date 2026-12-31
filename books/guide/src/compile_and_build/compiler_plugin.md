# 编译器插件（`cjcj.plugin`）

自 `v0.0.9` 起，`cjcj` 开放完整的编译器插件体系。开发者可基于公开 SDK 包 `cjcj.plugin` 编写在编译期介入解析、语义检查与 CHIR 中间表示（IR）改写的插件，并将其构建为**宿主原生动态库**（`.so` / `.dylib` / `.dll`）或**沙箱化 WASI WebAssembly 模块**（`.wasm`），同时无缝接入 `cjc`、`cjpm` 与 `LSPServer`。

---

## 运行模式与协议边界

`cjcj.plugin` 当前实现 **Protocol v2 / ABI v1**（常量 `PLUGIN_ABI_V1: UInt32 = 1u32`）。无论采用哪种产物形态，编译器与插件之间均交换结构化的不可变快照与补丁计划（`IrPatchPlan`），句柄仅包含阶段局部 ID 与元数据，不向插件暴露编译器内部内存地址：

| 产物形态 | 载体文件 | 执行方式 | 适用场景 |
|---|---|---|---|
| **原生动态库（`native`）** | `.so` / `.dylib` / `.dll` | 由编译器进程内直接加载，通过 `@C` 导出函数 `cjcj_plugin_v2_dispatch` / `cjcj_plugin_v2_free` 调用 | 信任代码、追求最低调用延迟的本地构建与框架工具 |
| **WASI Wasm 模块（`wasm`）** | `.wasm` | 在无目录预开放、无环境变量、无网络权限的受限 WASI 沙箱中运行；宿主持有常驻复用进程以降低重复拉起开销 | 跨宿主平台分发、团队共享、CI 或编辑器（LSP）中执行第三方插件 |

> **安全提示**
>
> 原生动态库在编译器与语言服务器进程内直接运行，请仅加载受信任的原生插件。面向不可信仓库或跨平台分发场景，优先选择 WASI `.wasm` 目标。

---

## 编译期生命周期与执行顺序

当一次编译启用多个插件时，编译器按 `PluginMeta.priority` **升序**依次调度各阶段钩子；优先级相同时按命令行（或 `cjpm.toml` 解析后的）传入顺序执行。任一阶段产生 `Severity.ERROR` 诊断时，编译器将中止后续阶段。

```text
源码解析 & 宏展开
   │
   ▼  ① on-parse        ── DeclarationGeneratorRegistry（生成虚拟源文件、顶层声明、成员或替换函数体）
符号重索引 & 语义检查
   │
   ▼  ② on-sema         ── SemaCheckerRegistry（读取声明、注解、调用点与跨包符号元数据，输出诊断与 QuickFix）
CHIR 降级
   │
   ▼  ③ on-chir-pre-opt ── IrLoweringRegistry.onPreOpt（改写 CHIR 函数参数、包装函数体、改写/替换直接调用）
CHIR 规范化与优化
   │
   ▼  ④ on-chir-post-opt── IrLoweringRegistry.onPostOpt（优化后检查、统计或二次改写，之后冻结函数体并写入 .cjo 元数据）
LLVM 代码生成与链接
```

关键生命周期语义如下：

1. **解析阶段（`on-parse`）**：在宏展开完成之后、包级重索引与增量分析之前运行。插件生成的虚拟源码文件使用包内已解析的导入，文件以 `__plugins__/<pkg>/<pluginId>/<fileName>` 虚拟路径纳入源码管理器。
2. **语义阶段（`on-sema`）**：在声明类型与重载决议完成、进一步解糖之前运行。插件可读取当前包及导入包持久化在 `.cjo` 中的插件元数据（`SymbolRef.getPluginMeta`），并写入新的键值对（`writeSymbolMeta`）供下游阶段或依赖包读取。
3. **CHIR 改写阶段（`on-chir-pre-opt` / `on-chir-post-opt`）**：编译器对应用补丁后的每个函数体执行 `ChirArenaVerifier` 校验。
   - 通过 `appendHiddenParam` 追加隐藏参数时，编译器保留 `.cjo` 中的用户可见签名供前端语义检查，同时为降级后的函数生成独立的链接符号名（`@<mangled>$plugin$<key>`），防止未启用对应插件的调用方误按旧调用约定链接。
   - 当插件注册了任意 IR 钩子时，仅导出接口的构建（如 `--output-type=cjo`）同样会执行降级以保证导出的插件元数据与完整构建一致。跨包使用时，提供方与调用方均需启用对应插件。

---

## `cjcj.plugin` 公开 SDK API

插件只需 `import cjcj.plugin.*` 并为唯一的公共、默认可构造 `CompilerPlugin` 子类标注 `@CompilerPlugin` 注解。编译器会在宏展开前自动消费该注解，并按目标平台合成入口代码及链接 `cjcj.plugin` SDK 归档：

- 构建为动态库（`--output-type=dylib`）：自动合成 `cjcj_plugin_v2_dispatch` 与 `cjcj_plugin_v2_free` 转发至 `PluginRuntime.dispatchNative` / `PluginRuntime.freeNative`。
- 构建为 WASI 模块（`--target=wasm32-wasi`）：自动合成 `main() { PluginRuntime.run(<PluginClass>()) }`。

若不使用 `@CompilerPlugin` 注解，也可自行编写 `main()` 调用 `PluginRuntime.run(MyPlugin())` 或导出上述 `@C` 入口函数。

### 1. 插件入口与元信息

```cangjie
public const PLUGIN_ABI_V1: UInt32 = 1u32

public enum IncrementalMode { | INPUT_HASHED | FULL_REBUILD }
public enum OptionType { | BOOL | INT | STRING }

public class OptionSpec {
    public OptionSpec(
        public let name: String,
        public let kind: OptionType,
        public let defaultVal!: String = "",
        public let required!: Bool = false,
        public let doc!: String = ""
    )
}

public class PluginMeta {
    public PluginMeta(
        public let id: String,
        public let version: String,
        public let abiVersion!: UInt32 = PLUGIN_ABI_V1,
        public let priority!: Int32 = 0,
        public let incremental!: IncrementalMode = IncrementalMode.INPUT_HASHED,
        public let options!: Array<OptionSpec> = []
    )
}

public open class CompilerPlugin {
    public open prop meta: PluginMeta
    public open func registerGenerators(reg: DeclarationGeneratorRegistry): Unit
    public open func registerCheckers(reg: SemaCheckerRegistry): Unit
    public open func registerLowering(reg: IrLoweringRegistry): Unit
}
```

- `id` 与选项键名仅允许 ASCII 字母、数字、`_`、`.` 与 `-`。
- `options` 定义插件接受的选项模式：布尔值校验为 `true` / `false`，整数须落入 `Int64` 范围；标记 `required: true` 的选项缺失时编译直接报错，其余选项由宿主在调用钩子前自动填入 `defaultVal`。
- `incremental` 默认为 `IncrementalMode.INPUT_HASHED`：编译器将插件路径顺序、产物二进制内容哈希与排序后的生效选项纳入增量缓存指纹。若插件行为依赖外部环境或每次必须强制重跑，应设为 `IncrementalMode.FULL_REBUILD`。

### 2. 上下文、符号元数据与结构化诊断

所有阶段上下文均继承自 `PluginContext`：

| 方法 / 属性 | 说明 |
|---|---|
| `packageName: String` / `targetTriple: String` | 当前正在编译的包全名与有效目标 triple |
| `boolOption(key)` / `intOption(key)` / `stringOption(key)` | 读取经模式校验并补全默认值后的插件选项 |
| `writeSymbolMeta(sym, key, value)` | 为符号写入字符串元数据，并随 `.cjo` 持久化给下游包 |
| `readSymbolMeta(sym, key): Option<String>` | 读取当前包或跨包导入符号上的插件元数据 |
| `report(d: Diagnostic)` | 上报带错误码、关联位置、提示语与自动修复建议的结构化诊断 |
| `reportError` / `reportWarning` / `reportNote` | 快捷诊断上报（支持携带 `Span` 或无位置信息） |

结构化诊断与修复类型定义如下（`Span` 使用 **1-based** 行列号，结束位置为**左闭右开**）：

```cangjie
public enum Severity { | ERROR | WARNING | NOTE }

public class Span(file: String, startLine: Int32, startCol: Int32, endLine: Int32, endCol: Int32)
public class RelatedSpan(span: Span, message: String)

public class TextEdit(span: Span, replacement: String) {
    public static func insertBefore(span: Span, text: String): TextEdit
    public static func insertAfter(span: Span, text: String): TextEdit
    public static func replace(span: Span, text: String): TextEdit
    public static func delete(span: Span): TextEdit
}

public class QuickFix(title: String, edits: Array<TextEdit>)

public class Diagnostic(
    severity: Severity,
    message: String,
    span: Span,
    code!: String = "",
    related!: Array<RelatedSpan> = [],
    fixes!: Array<QuickFix> = [],
    hint!: Option<String> = None
)
```

符号、类型、注解与调用点模型包括：

- `SymbolRef`：提供 `id`、`name`、`qualifiedName`、`mangledName`、`kind`、`signature`、`declSpan`、`annotations`、`paramTypes`、`returnType`、`pluginMeta`、`userParamCount`，以及 `hasAnnotation(name)`、`getAnnotation(name)`、`hasPluginMeta(key)`、`getPluginMeta(key)`。
- `AnnotationInfo`：提供 `name`、`args: HashMap<String, ConstValue>`、`positionalArgs: Array<ConstValue>` 与 `span`。`ConstValue` 支持 `BOOL(Bool)`、`INT(Int64)`、`FLOAT(Float64)`、`STRING(String)`、`IDENT(String)` 与 `LIST(Array<ConstValue>)`。
- `TypeRef`：提供 `name`、`mangledName`、`typeArgs` 与 `isGeneric`。
- `CallSiteInfo`：提供 `caller: SymbolRef`、`callee: SymbolRef`、`argTypes: Array<TypeRef>` 与 `span: Span`。

### 3. 声明生成钩子（`on-parse`）

`DeclarationGeneratorRegistry` 支持按包或按自定义注解名注册回调：

- `onPackage(f: (DeclGenContext) -> Unit)`
- `onAnnotated(name: String, f: (DeclGenContext, SymbolRef) -> Unit)`

`DeclGenContext`（继承 `PluginContext`）提供 4 种源码级补丁操作：

- `addFile(fileName: String, source: String)`：向当前包添加虚拟 `.cj` 源文件（文件名须以 `.cj` 结尾且同包内不可重名）。
- `addTopLevelDecl(source: String)`：向当前包注入顶层声明。
- `addMember(target: SymbolRef, memberSource: String)`：向目标类型（类/结构体等）追加成员声明。
- `replaceBody(target: SymbolRef, newBodySource: String)`：替换目标函数的函数体源码。

### 4. 语义检查钩子（`on-sema`）

`SemaCheckerRegistry` 接收 `SemaCheckContext`（继承 `PluginContext`），支持 4 种注册粒度：

- `onPackage(f: (SemaCheckContext) -> Unit)`
- `onDecl(f: (SemaCheckContext, SymbolRef) -> Unit)`
- `onAnnotated(name: String, f: (SemaCheckContext, SymbolRef) -> Unit)`
- `onCall(f: (SemaCheckContext, CallSiteInfo) -> Unit)`

### 5. CHIR IR 改写钩子（`on-chir-pre-opt` / `on-chir-post-opt`）

`IrLoweringRegistry` 提供 `onPreOpt` 与 `onPostOpt` 两个入口，回调签名为 `(IrContext, IrModuleView) -> Unit`：

- **`IrContext`**（继承 `PluginContext`）：携带 `types: IrTypes`（内置 `int32`、`int64`、`bool`、`unit`、`string` 与 `resolveType(qualifiedName)`）及重载 `writeSymbolMeta(fn: IrFuncHandle, key, value)`。
- **`IrModuleView`**：
  - `functions(): Array<IrFuncHandle>`
  - `functionsWithAnnotation(name: String): Array<IrFuncHandle>`
  - `callsWhere(predicate: (IrCallHandle) -> Bool): Array<IrCallHandle>`
- **`IrFuncHandle`**：
  - 属性 `symbol: SymbolRef`、`stableKey: Int32`（基于修饰名的稳定整型键）、`userParamCount: Int64`
  - `appendHiddenParam(name: String, paramType: TypeRef): IrParamHandle` 与 `hiddenParam(name: String): IrParamHandle`
  - `wrapBody(before!: Option<IrExpr> = None, after!: Option<IrExpr> = None)`、`insertBefore(expr: IrExpr)`、`insertAfter(expr: IrExpr)`
- **`IrCallHandle`**：
  - 属性 `enclosingFunc: IrFuncHandle`、`caller: SymbolRef`、`callee: SymbolRef`
  - `appendArgs(args: Array<IrExpr>)`、`rewriteCallArgs(args: Array<IrExpr>)`、`replaceCall(calleeQualifiedName: String, args: Array<IrExpr>)`
- **IR 表达式构造器**：
  - `IrCall(receiver, methodName, args)`、`IrStaticCall(qualifiedName, args)`、`IrParam(handle)`
  - `IrConstInt32(value)`、`IrConstInt64(value)`、`IrConstBool(value)`、`IrConstString(value)`

---

## 完整插件示例

下例演示了一个涵盖声明生成、跨包 `.cjo` 元数据读写、带 QuickFix 的语义检查与 CHIR 隐藏参数注入的完整插件：

<!-- code_check_manual -->

```cangjie
package compose_plugin

import cjcj.plugin.*

@CompilerPlugin
public class ComposePlugin <: CompilerPlugin {
    public override prop meta: PluginMeta {
        get() {
            PluginMeta("cangjie.compose", "1.0.0", options: [
                OptionSpec("metrics", OptionType.BOOL, defaultVal: "false"),
                OptionSpec("changed", OptionType.INT, defaultVal: "7"),
                OptionSpec("runtime", OptionType.STRING, defaultVal: "compose_rt")
            ])
        }
    }

    public override func registerGenerators(reg: DeclarationGeneratorRegistry): Unit {
        reg.onAnnotated("Stable", { ctx, sym =>
            ctx.writeSymbolMeta(sym, "compose.stable", "true")
            ctx.addMember(sym, "public func __isStable(): Bool { true }")
        })
    }

    public override func registerCheckers(reg: SemaCheckerRegistry): Unit {
        reg.onCall({ ctx, call =>
            if (call.callee.hasAnnotation("Composable") && !call.caller.hasAnnotation("Composable") &&
                !call.caller.hasAnnotation("Entry")) {
                let fix = QuickFix(
                    "Annotate the caller with @Composable",
                    [TextEdit.insertBefore(call.caller.declSpan, "@Composable\n")]
                )
                ctx.report(Diagnostic(
                    Severity.ERROR,
                    "Only composable functions can call " + call.callee.name,
                    call.span,
                    code: "COMPOSE001",
                    related: [RelatedSpan(call.callee.declSpan, "Declared here")],
                    fixes: [fix],
                    hint: Some("Use a composable caller")
                ))
            }
        })
    }

    public override func registerLowering(reg: IrLoweringRegistry): Unit {
        reg.onPreOpt({ ctx, module =>
            let runtime = ctx.stringOption("runtime")
            for (fn in module.functionsWithAnnotation("Composable")) {
                let composer = fn.appendHiddenParam("$composer", ctx.types.resolveType(runtime + ".Composer"))
                fn.appendHiddenParam("$changed", ctx.types.int32)
                ctx.writeSymbolMeta(fn, "compose.arity", fn.userParamCount.toString())
                fn.wrapBody(
                    before: Some(IrCall(IrParam(composer), "startRestartGroup", [IrConstInt32(fn.stableKey)])),
                    after: Some(IrCall(IrParam(composer), "endRestartGroup", []))
                )
            }
            for (call in module.callsWhere({ c => c.callee.hasPluginMeta("compose.arity") })) {
                if (call.caller.hasAnnotation("Entry")) {
                    call.appendArgs([
                        IrStaticCall(runtime + ".currentComposer", []),
                        IrConstInt32(Int32(ctx.intOption("changed")))
                    ])
                } else {
                    call.appendArgs([
                        IrParam(call.enclosingFunc.hiddenParam("$composer")),
                        IrParam(call.enclosingFunc.hiddenParam("$changed"))
                    ])
                }
            }
        })
        reg.onPostOpt({ ctx, module =>
            if (ctx.boolOption("metrics")) {
                ctx.reportNote("functions=${module.functions().size}")
            }
        })
    }
}
```

---

## 通过 `cjc` 构建与加载插件

### 构建插件产物

```shell
# 构建宿主原生动态库（Linux 为 .so，macOS 为 .dylib，Windows 为 .dll）
cjc compose_plugin.cj --output-type=dylib -o libcompose.so

# 构建沙箱化 WASI Wasm 插件（需已安装 wasm 交叉目标）
cjc compose_plugin.cj --target=wasm32-wasi -o compose.wasm
```

### 在编译业务代码时加载插件

```shell
# 加载原生动态库插件并传入插件选项
cjc app.cj \
    --plugin ./libcompose.so \
    --plugin-option cangjie.compose:metrics=true \
    --plugin-option cangjie.compose:changed=7 \
    -o app

# 加载 WASI Wasm 插件（--plugin-arg 为 --plugin-option 的别名）
cjc app.cj \
    --plugin ./compose.wasm \
    --plugin-arg cangjie.compose:metrics=true \
    -o app
```

- `--plugin` 与 `--plugin-option`（别名 `--plugin-arg`）均可重复指定；同一选项键重复出现时以最后一次传入为准。
- 选项值必须非空，可以包含额外的 `:` 或 `=` 字符。
- 运行 `.wasm` 插件时，编译器优先选用 `wasmtime` 执行引擎（常驻进程复用以减少开销），在 `wasmtime` 不可用或无法解析仓颉异常指令时自动回退至 Node WASI 运行时。

---

## 在 `cjpm.toml` 中构建与声明插件

### 1. 构建插件包（插件发布方）

在插件工程的 `cjpm.toml` 中将 `[package].output-type` 设为 `"compiler-plugin"`，可选配置 `plugin-id` 与 `plugin-target`：

```toml
[package]
cjc-version = "1.0.0"
name = "compose"
version = "1.0.0"
output-type = "compiler-plugin"
plugin-id = "cangjie.compose"    # 可选；未设置时默认使用包名
plugin-target = "native"         # 可选："native"（默认）或 "wasm"
```

- 执行 `cjpm build` 时，除产出插件二进制外，还会在同目录生成 `<artifact>.plugin.json` 校验清单，记录 `id`、`version`、`target`、`artifact` 路径与二进制 `sha256` 摘要。
- `plugin-target = "native"` 默认构建当前宿主平台动态库（即便业务处于交叉编译场景下，插件仍需运行于编译宿主）。
- 可通过 `cjpm build --plugin-target=wasm` 或 `cjpm build --plugin-target=native` 在命令行覆盖构建目标。

### 2. 在业务工程中引入插件（插件使用方）

在模块或工作空间根目录的 `cjpm.toml` 中通过 `[compiler-plugins]` 声明插件：

```toml
[compiler-plugins]
compose = { path = "../compose", options = { metrics = true, changed = 7 } }
router  = { git = "https://example.org/router.git", tag = "v1.0.0", target = "wasm" }
serde   = { artifact = "plugins/serde.wasm", apply-to = ["app.model", "app.model.*"] }
```

各字段规则如下：

| 字段 | 说明 |
|---|---|
| `path` / `git` / `artifact` / `wasm` | **必须且只能指定一个来源**。`path` 与 `git` 指向 `output-type = "compiler-plugin"` 源码包；`artifact` 指向预编译 `.so`/`.dylib`/`.dll`/`.wasm`；`wasm` 仅接受 `.wasm`。相对路径以声明该条目的 `cjpm.toml` 所在目录为基准。 |
| `tag` / `branch` / `commitId` | 仅可与 `git` 来源组合，且最多指定其中一个（`commitId` 须为完整的 40 或 64 位十六进制 SHA）。 |
| `target` | 仅限 `path` / `git` 源码插件，取 `"native"` 或 `"wasm"`，覆盖插件包自身的 `plugin-target`。 |
| `id` | 覆盖插件声明或清单中的插件 ID；未指定且无清单时回退为条目键名。 |
| `enabled` | 布尔值（默认 `true`），设为 `false` 可临时跳过该插件。 |
| `apply-to` | 字符串数组，限定插件生效的模块或包范围。省略或为空数组时作用于当前模块全部包；模块名匹配整个模块，包名精确匹配指定包，`pkg.*` 匹配其各级子包。 |
| `options` | 键值对表，值支持字符串、整数或布尔值，由 `cjpm` 自动展开为 `--plugin-option <id>:<key>=<value>`。 |

工作空间成员默认继承工作空间根级的 `[compiler-plugins]` 配置，并可通过同名条目覆盖；源码插件的构建缓存存放在 `<target-dir>/compiler-plugins`。

---

## 与 `LSPServer` 的编辑器联动

`LSPServer` 直接复用编译器前端的插件加载器与 WASI 运行时，在编辑器中提供插件的实时语义体验：

1. 使用 `cjpm` 导出包含插件参数的编译数据库：

   ```shell
   cjpm build -i --export-compile-commands /abs/path/to/compile_commands.json
   ```

2. 在编辑器的 LSP 初始化选项（或 `workspace/didChangeConfiguration`）中指向该 `compile_commands.json`（详见 [语言服务器工具指南](../../tools/cangjie-language-server/LSPServer_manual.html)）。
3. `LSPServer` 会从每条编译命令中解析 `--plugin` 与 `--plugin-option`（相对路径基于命令的 `directory` 解析），在后台快照上运行 `on-parse` 生成器与 `on-sema` 检查器：
   - **实时诊断**：插件输出的 `Diagnostic`（含插件 ID、可选错误码 `code` 与关联位置 `related`）直接通过 `textDocument/publishDiagnostics` 展示。
   - **自动修复（QuickFix）**：插件附带的 `QuickFix` 与 `TextEdit` 通过 `textDocument/codeAction` 映射为 LSP `WorkspaceEdit`。
   - **生成声明补全**：`on-parse` 生成的成员与顶层声明自动进入补全索引，尾随点号（`.`）补全场景下也会执行探测以保留插件生成的成员候选项。
4. 修改 `[compiler-plugins]` 配置或升级插件产物后，重新运行 `cjpm build -i --export-compile-commands ...` 并触发配置/监视文件刷新即可生效。
