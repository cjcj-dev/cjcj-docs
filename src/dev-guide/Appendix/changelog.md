# 版本变更日志 (`v0.0.1`–`v0.0.5`)

本页汇总 `cjcj` 历次公开发布的核心里程碑、关键改进与后续演进方向。完整构建产物与校验和可在 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases) 获取。

---

## `v0.0.5`（2026-12-24 · 当前最新正式版）

在 `v0.0.4`（LLVM 23.1.8 全平台升级）基础上，聚焦 **Wasm32 GC 性能深度优化**、**托管栈图 Fail-Closed 守卫闭环**、**优化与 GC 差分测试 Oracle** 与 **发布流水线稳定性加固**，并通过全部 **5 宿主 / 15 目标**完整自举与实机冒烟验证。

- **Wasm32 GC 分配与 Mark-Sweep 优化**：`cangjie-runtime` Wasm32 堆分配器引入块内位图游标、4 级空闲区间索引、TLAB 批量分配、双位图交换与 `CJ_WASM_GOGC` 触发节奏控制，完整通过 `wasi` / `reactor` / `wasi-threads` / `js-threads` 测试套件。
- **托管栈图 Fail-Closed 守卫与 5 处安全点/栈图闭环**：
  - 运行时 `StackMapBuilder::GetFrameEntry` 与 `StackGrowStackInfo::RecordStackPtrsImpl` 启用 `PC_MISS` / `ZERO_ENTRIES` `CHECK_DETAIL` 守卫，杜绝栈图缺失导致静默漏根。
  - LLVM 23 后端补齐 X86-64 / AArch64 下栈溢出调用、异常抛出、元数据地址及快速路径 WinEH 栈图记录，修正 `Local.cpp::callsGCLeafFunction` 对 `"cj2c"` 外部调用的 `TargetLibraryInfo` 误判。
  - `CJRuntimeLowering` 为 `cj_pre_initialize_package`、`cj_dump_heap_data`、`cj_stop_cpu_profiling` 标记 `SafepointCapable=true` 并移除错误属性。
- **优化与 GC 差分测试套件**：新增 `tests/gc_opt_differential/`，自动对 `-O0` 与 `-O2` / `-O2 -g` / `-O3` / `ThinLTO` / `ThinLTO-static` 及 `cjHeapSize=8MB` 高频 GC 场景做输出比对，内置 25 项故障注入自检（`--self-test`）。
- **CI 发布稳定性**：GitHub API `/jobs` 查询启用分页与瞬态 5xx 退避重试。
- **组件版本锚点**：`cjcj` `97c7d9cd3f` · `cjcj-llvm` `2e28c5a624`（LLVM 23.1.8）· `cangjie-runtime` `b458a8a764` · `cangjie-compiler`（CJDB / LLDB 23）`29652e3e6f`。

---

## `v0.0.4`（2026-12-24）

将底层编译器与调试器基础设施从 LLVM 15 全面升级至 **LLVM 23.1.8**，完成最小侵入式 Pass 架构与全平台 `cjdb`（LLDB 23）落地。

- **LLVM 23.1.8 升级与最小侵入式 `llvm_passes`**：全面迁移至 Opaque Pointers、`memory(...)` 属性与 `DbgRecord`；仓颉 Pass 独立为插件/归档，上游 `PassBuilder`/`PassRegistry.def` 零行侵入修改；`-Os` / `-Oz` 启用 `optsize` / `minsize`（`-Oz` 禁 machine outlining）；新增 `cj-ir-verify`（`CJCJ_VERIFY_IR=1`）。
- **紧凑栈图与跨平台栈展开**：启用入口相对函数映射表与跨函数共享叶栈图；强制托管函数保留帧指针；修复 Win64 `STATEPOINT` 后置 `NOP` 标签偏移 +1 缺陷与 AArch64 栈展开保护。
- **大型社区项目兼容性修复**：集中修复 `fountain` 等社区项目涉及的 Local Mode 三态泛型重载与特化、组织限定宏库解析、符号链包遍历、CJO 局部声明导入与默认参数接收者实例化。
- **ZGC 与 Wasm32 加固**：重构 `ZRelocateStoreBufferInstallBasePointersTask` 线程遍历消除限堆 AB-BA 死锁；适配 LLVM 23 下的 `wasm32-wasi` 独立 `wasm-ld` 链接与弱隐藏 `__cpp_exception` tag。
- **全平台 `cjdb`（LLDB 23）开箱可用**：打包独立 Python 3.11 与正确配置的 Linux `$ORIGIN/../lib` RPATH 及 Darwin 动态库；编译器专用 4 GB 堆下限与 `cjUncommit=0` 策略扩展至 Windows 与 macOS。

---

## `v0.0.3`（2026-12-22）

基于 `v0.0.2` 纯自举链路，扩展全原生平台 Local Mode 能力并引入多项中端/链接期性能优化。

- **全非 Wasm 原生平台启用 Local Mode**：将 Local Mode 降级能力从 Linux x64 扩展至 Linux aarch64、macOS（ARM64 / Intel）与 Windows x64。
- **CHIR 与链接期优化**：新增 CHIR 尾递归消除、只读静态量优化、零长 `VArray` 初始化跳过、ThinLTO 封闭可见性 WPD 去虚化以及 Caller-Locality 函数排序。
- **后端与运行时加固**：修复 AArch64 / X86 尾部调用返回地址边界（`AvoidTrailingCall`）、Windows COFF `.cjfuncmap` 节属性、Linux `MREMAP` 边界与 `Regex.split` 行为。
- **`cjpm` 与归档规范化**：修复 LTO 模式自动叠加 `--output-type=obj` 导致的构建失败，默认静默冗余 `[Monitor]` 日志；统一 Windows 交叉编译归档命名为 `windows-x64-*`。

---

## `v0.0.2`（2026-12-19）

`cjcj` 首个全自举 + 分代并发 ZGC + 全 5 宿主 / 15 目标矩阵的正式里程碑版本。

- **全栈性能优化**：CHIR + LLVM 双层 PEA 与栈分配、去虚化与预特化 `TypeInfo`、`Option<Ref>` Niche 压缩、`.cjo` 接口/实现体哈希分离增量编译、Fuel 预算优化管线、`RevisionQueryEngine` 与 `--time-trace`。
- **分代并发 ZGC 上线**：年轻代/老年代并发回收、缓存行对齐 `cjthread` 调度队列与亚毫秒 STW 停顿。
- **轻量可重定位分发**：默认 LLD + `--gc-sections`，全面移除 `libboundscheck` 外部依赖；首次覆盖 Linux / macOS / Windows 5 宿主与 Android / OHOS / iOS / Wasm32 交叉编译整合包及独立 `stdx`。

---

## `v0.0.1`（2026-07-25 · Pre-release）

首个公开预发布版本，完成纯仓颉自举编译器主线闭环（`lex` → `parse` → `sema` → `chir` → `codegen` → `driver`），提供 Linux x64 / aarch64、macOS ARM64 / Intel 与 Windows x64 五大宿主平台可重定位 SDK。

---

## 演进路线展望

面向 `v0.0.6` 及后续版本，研发重点将围绕以下方向持续推进：

1. **编译器与代码生成性能**：持续优化 CHIR 索引扫描与晚期去虚化清理、原生结构体拷贝早降级、面向目标 CPU 的向量化/指令调度以及前端多核并发吞吐。
2. **Local Mode 成熟化**：持续打磨接收者捕获、默认参数辅助函数与复杂泛型场景下的模态语义，并评估与工具链（`cjfmt` / `LSPServer`）的完整协同。
3. **WebAssembly 生态拓展**：推进 WASI 0.3 异步能力、多段线性栈并发 JSPI 与更广泛的标准库支持。
4. **工程质量与上游同步**：依托 `gc_opt_differential` 持续扩大差分模糊测试覆盖面，保持与上游仓颉语言特性、标准库及 LLVM 23+ 安全修复的同步。
