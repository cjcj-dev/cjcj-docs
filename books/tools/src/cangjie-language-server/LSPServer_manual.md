# 语言服务器工具

## 功能简介

`Cangjie Language Server`（`LSPServer` / `cangjie-lsp`）是面向 IDE 与编辑器的仓颉语言服务器后端，通过标准输入输出（stdio）上的 JSON-RPC 2.0 帧协议提供代码补全、悬停提示、定义跳转、查找引用、文档高亮、文档符号、语义重命名、实时诊断与自动修复（Code Action / QuickFix）等语言服务能力。

自 `v0.0.9` 起，语言服务器采用纯仓颉重写，直接链接自举编译器前端包与 `stdx.encoding.json`（不再启动或链接旧版 C++ LSP 后端），并引入**非阻塞异步后台分析管线**、**每脏包增量缓存与错误恢复**、**确定性宏展开缓存**以及 **`cjcj.plugin` 编译器插件实时联动**。

---

## 启动参数

```shell
--sdk <path>            指定待分析目标 SDK 根目录（如 $CANGJIE_HOME），也可写作 --sdk=<path>
--lang <auto|zh|en>     可选参数，选择终端日志与诊断语言（也可写作 --lang=<auto|zh|en>）
-h, --help              打印命令行帮助信息
-v, --version           打印语言服务器版本信息
```

启动示例：

```shell
cangjie-lsp --sdk "$CANGJIE_HOME" --lang=zh
```

> **说明**
>
> `--sdk` 用于显式选择分析目标标准库与模块接口所在目录，不会被语言服务器宿主自身的运行环境静默覆盖。

---

## 异步后台分析管线与快照模型

`v0.0.9` 重写了请求读取与语义分析之间的线程协作模型，避免编辑含宏或大型工程时阻塞编辑器交互：

1. **顺序编辑应用与 8 ms 合并窗口**：
   - 主读取线程严格按顺序对内存文档缓冲应用增量 UTF-16 `textDocument/didOpen`、`didChange` 与 `didClose` 编辑，并递增文档代际号（generation）。
   - 后台工作线程在首次分析后为连续输入保留 **8 ms** 的编辑合并窗口，始终拉取最新一代的打开文档缓冲、URI 映射、工程配置与监视文件事件。
   - 当新编辑到达时，旧代际的排队任务会被直接取代，正在进行的分析任务在包边界与索引边界协作取消；发布诊断与切换快照前会再次校验代际号，确保不向编辑器回写过期诊断。
2. **非阻塞只读快照查询**：
   - 键入期间，`textDocument/hover`、`textDocument/definition`、`textDocument/references`、`textDocument/documentHighlight`、`textDocument/documentSymbol` 与 `textDocument/completion` 直接查询最新完成的语义快照，不阻塞等待后台分析完成。
   - 文档首次分析尚未完成时返回 `null` 或空列表；冷启动或存在挂起分析期间，`textDocument/completion` 会将结果标记为 `isIncomplete: true`。
   - 文档关闭、监视文件变更或配置变更会立即失效当前选定的工程图，依赖新工程图的请求会顺延处理，同时读取线程继续消费后续输入。
3. **语义重命名事务验证**：
   - `textDocument/prepareRename` 与 `textDocument/rename` 要求客户端声明 `workspace.workspaceEdit.documentChanges` 能力，在后台工作线程执行完整的语义重校验：对候选修改生成临时 `.cjo` 并跨依赖包验证所有引用绑定未发生遮蔽或语义破坏，若中途有新代际编辑到达则立即拒绝，不会修改工程构建产物目录。
4. **有序退出与清理**：
   - 收到 `shutdown` 后立即响应并丢弃挂起任务；收到 `exit` 或标准输入 EOF 时等待工作线程退出并释放所有缓存的编译器实例（正在前端执行的原生宏需返回后完成协作退出）。

---

## 增量包缓存、错误恢复与宏缓存

### 1. 每脏包单次编译与缓存复用

- 每次刷新按排序后的源文件路径、内容哈希、有效编译参数、编译数据库标识与内容哈希、语言设置、子包选择以及导入 `.cjo`、宏库和编译器插件的文件元数据比对指纹。
- 未改动包直接复用既有语义快照并更新文档版本号，仅对脏包执行单次编译。
- 编译数据库字节内容与路径未变化且源码路径解析一致时，直接复用已解析的命令表与工程依赖图。

### 2. 部分语义与宏错误恢复

- 包含局部错误的包仍可为未受影响代码提供解析后的标识符信息。
- 当出现语法或宏展开错误时，`hover`、`completion` 与 `definition` 可在配置与产物一致且请求行及前文未变化的前提下，回退查询该包最近一次成功的恢复快照（若跳转目标存在，目标位置同样需通过未改动校验）。
- 关闭打开的内存文档会立即清理该包的恢复快照，即使磁盘文件存在语法错误也不会残留过期缓存；重命名操作始终要求当前工程语义完整通过。

### 3. 确定性宏展开缓存与缓存诊断

| 环境变量 | 说明 |
|---|---|
| `CJCJ_MACRO_PURE` | 以逗号分隔的确定性宏全限定名列表（如 `macros.Identity`）。前端对列出的纯宏启用跨次编辑的展开结果复用，缓存上限 2,048 条（FIFO 淘汰），并在包失效或全部文档关闭时清空。请勿将依赖文件系统、时钟或可变状态的宏列入此变量。 |
| `CANGJIE_LSP_TRACE_CACHE=1` | 向 `stderr` 输出每次提交的包视图/文件视图计数、恢复快照使用情况、宏展开命中/未命中与常驻条目数，以及工程图复用诊断日志。 |

---

## 显式 `cjpm` 工程模式

无编译数据库时，语言服务器按目录聚合打开的 `.cj` 文件（配置 `workspaceFolders` 或 `rootUri` 时同时纳入同目录未打开的同级 `.cj` 文件，排除 `_test.cj`）。对于多包工程与带插件/宏/依赖的项目，推荐使用 `cjpm` 导出标准参数型编译数据库：

```shell
cjpm build -i --target-dir <selected-target> --export-compile-commands /abs/path/to/compile_commands.json
```

随后在 `initialize` 请求的 `initializationOptions` 或后续 `workspace/didChangeConfiguration` 中传入 `compilationDatabase`：

```json
{
  "method": "initialize",
  "params": {
    "locale": "zh-CN",
    "initializationOptions": {
      "lang": "auto",
      "compilationDatabase": "/abs/path/to/compile_commands.json"
    }
  }
}
```

- 工程模式仅索引编译数据库中列出的文件；打开的内存缓冲覆盖磁盘文件，关闭后自动恢复磁盘内容，并通过 `workspace/didChangeWatchedFiles` 刷新未打开源码与编译数据库。
- 跨包跳转与引用查找基于前端 `.cjo` 导出身份与真实源码声明匹配，不依赖跨实例指针或单纯名称匹配；修改依赖包的导出 API 后需重新执行 `cjpm build` 并通知语言服务器刷新。
- 将 `compilationDatabase` 设为空字符串可退回单目录独立文档模式。

---

## 编译器插件（`cjcj.plugin`）联动

`LSPServer` 原生支持在工程模式下加载并运行 `cjcj.plugin` 编译器插件（详见 [编译器插件（`cjcj.plugin`）](../../guide/compile_and_build/compiler_plugin.html)）：

- **自动识别参数**：从 `compile_commands.json` 的每条编译命令中读取 `--plugin` 与 `--plugin-option`（兼容空格与 `=` 写法，相对路径按命令 `directory` 解析），并复用与 `cjc` 一致的 WASI 插件运行器。
- **实时诊断与 QuickFix**：在编辑器快照上运行插件的解析生成器（`on-parse`）与语义检查器（`on-sema`）；插件诊断包含插件 ID、可选错误码与关联位置，附带的 `QuickFix` 通过 `textDocument/codeAction` 映射为 `WorkspaceEdit` 供编辑器一键应用。
- **生成声明补全**：插件在解析阶段生成的成员与顶层声明直接参与代码补全；即使在尾随点号（`.`）触发局部语法错误导致常规生成中止时，工作线程也会执行一次附加探测以保留插件生成的成员补全候选。
- **沙箱安全建议**：打开含原生动态库插件的编译数据库会在服务器进程内执行插件代码，请仅对受信任工程启用原生插件；对不可信工程优先在 `cjpm.toml` 中配置 WASI `.wasm` 插件产物。

---

## 语言协商、配置更新与语法覆盖

LSP 客户端可在 `initialize` 请求中同时提供标准的 `InitializeParams.locale` 与 `initializationOptions.lang`。语言服务器按以下优先级选择语言：

1. 有效的 `initializationOptions.lang`
2. 有效的 `InitializeParams.locale`
3. 命令行参数 `--lang`
4. 环境变量 `CJCJ_LANG` → `LC_ALL` → `LC_MESSAGES` → `LANG`

`auto` 在 Windows 上使用系统 UI 语言作为后备，无法判断时回退英文；`zh-CN` / `zh-TW` 等归入 `zh`，`en-US` 等归入 `en`。

会话期间可通过 `workspace/didChangeConfiguration` 动态更新 `lang`（`auto` / `zh` / `en`）或 `compilationDatabase`；语言切换后新产生的日志、诊断标签与提示文本立即采用新语言，LSP 方法名、JSON 字段名、枚举值与诊断 `severity` 保持稳定。

当前语法与语义服务全面覆盖 `v0.0.9` 语言与编译扩展，包括内联汇编 `asm(...)` 与顶层 `globalAsm(...)`、`@RuntimeFn`、`@CompilerPlugin`、`@JS[...]`、`@C[align]` / `@C[packed]` 以及对齐最新官方规范的 Local Mode（`@local`）。
