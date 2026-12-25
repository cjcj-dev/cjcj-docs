# 分代并发 ZGC 运行时

`cjcj` 在 `cangjie-runtime` 中实现了完整的**分代并发 ZGC（Generational ZGC）**垃圾回收器，借鉴 HotSpot Generational ZGC 的核心设计并深度适配仓颉的对象模型与 `cjthread` 轻量级协程调度模型，在保证高吞吐的同时将 STW（Stop-The-World）停顿稳定控制在亚毫秒级。

---

## 核心架构特性

1. **分代并发回收（Young / Old）**
   - 将托管堆按生命周期划分为**年轻代（Young Generation）**与**老年代（Old Generation）**，绝大多数短命对象在年轻代被高频并发回收，长寿对象按动态年龄阈值（Tenuring Threshold）晋升至老年代。
   - 年轻代与老年代的标记、引用处理、转移（Relocation）均在应用线程运行期间并发完成，STW 仅用于极短的阶段切换与初始根同步。
2. **着色指针与自愈屏障**
   - 托管对象引用采用着色指针编码，读写屏障在访问陈旧引用时完成自愈与转发，避免全局长时间暂停；编译器后端在精确安全点区间内自动消除被支配的冗余对象字段与数组元素 ZGC 屏障，并在年轻代/老年代并发标记中直接统计叶子引用对象。
   - 写屏障与 `cjthread` 调度热路径经过缓存行对齐（运行队列 128 字节对齐）与无虚派发优化；新 TLAB 采用 **8 KiB 步进式渐进清零**避免提前退役浪费，`cjthread` 跨 carrier 线程复用时自动保留 **256 KiB** 以内的已扩容协程栈（并在精确命中 `sp == stackGuard` 哨兵边界时确保至少翻倍扩容一次），降低多核竞争、`mmap` 锁争用与尾延迟。
3. **单趟线程握手与安全点（Handshake & Safepoint）**
   - 采用带自旋退避的单趟 STW 同步与双重检查 `ThreadSMR` 唤醒机制（`WaitForCompletion` / `HandshakeSpinYield`），配合紧凑入口相对函数映射表（Entry-Relative StackMap），强制托管函数保留帧指针、启用 `PC_MISS` / `ZERO_ENTRIES` **fail-closed 守卫**，并通过单次二分查找 `FindRow` 与栈水位线原地读取位图扫描根指针，兼顾零漏根安全与低扫描开销。
4. **弹性物理内存归还（Uncommit）**
   - 后台 Uncommitter 线程按延迟策略将长时间空闲的堆页归还给操作系统，在峰值过后自动回落进程 RSS；对于短命批处理进程（如编译器自身），可显式关闭 Uncommit 换取吞吐。
5. **编译器专用堆默认策略**
   - 自 `v0.0.4` 起，`cjc` 编译器进程自身在 Linux、macOS 与 Windows 全平台默认采用 **4 GB 堆下限 + `cjUncommit=0`** 的内嵌配置，减少大规模工程编译时的 GC 触发频次（用户编译出的业务程序仍使用标准默认堆配置）。

---

## 纯仓颉自举运行时组件（`cjcj-runtime`）与直接仓颉 ABI

自 `v0.0.8` 起，`cjcj` 将原本由 C/C++ 实现的运行时子系统分层迁移至纯仓颉编写的 **[`cjcj-runtime`](https://github.com/cjcj-dev/cjcj-runtime)** 包体系，并在构建期通过 [`--freestanding`](../FFI/cangjie-c.md#裸机与无运行时编译--freestanding及裸指针原子操作) 模式直接合入标准运行时库（Wasm32 平台的默认纯仓颉 `rt_wasm` 堆详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md#wasm32-垃圾回收自举纯仓颉堆与运行时改进)）：

- **原生 `libcangjie-runtime` 纯仓颉包合入（`CJCJ_SELFHOST_RUNTIME=ON`）**：在 Linux `x86_64` 原生构建中默认开启 `CJCJ_SELFHOST_RUNTIME=ON`（配合 `CJCJ_SELFHOST_EXTENDED_PACKAGES=AUTO|ON|OFF`，可通过 `-DCJCJ_SELFHOST_RUNTIME=OFF` 切回纯 C++ 对照构建），以 `cjc --freestanding -O2` 编译 `rt_asm`（含 `<300` 行架构汇编）、`rt_sys`、`rt_mem`、`rt_obj`、`rt_loader`、`rt_sync` 与 `rt_eh` 共 7 个纯仓颉运行时包，直接从 `libcangjie-runtime.{so,a}` 导出 88 个纯仓颉 ABI 符号（`_CN6rt_obj*`、`_CN7rt_sync*`、`_CN9rt_loader*`、`_CN5rt_eh*` 及轻量包生命周期桩）并随 SDK 产出对应的 `modules/*.cjo` 接口文件。对尚未切换调用约定的 C++ 与存量二进制调用方，链接阶段通过零指令开销的 ELF `--defsym` 符号别名（`CJ_MCC_*` / `MCC_*` → `_CN6rt_obj*`）保持二进制兼容。
- **编译器直接仓颉运行时调用约定（`--runtime-abi=cangjie`）**：`cjc` 新增 [`--runtime-abi=[legacy-c|cangjie]`](../Appendix/compile_options.md#--runtime-abilegacy-ccangjie) 选项（当前默认 `legacy-c`）。指定 `--runtime-abi=cangjie` 时，代码生成器将 `TypeInfo` 类型种类谓词查询直接降级为对 `rt_obj` 纯仓颉函数（标记 `gc-leaf-function`，调用点无需生成 `gc.statepoint`）的原生仓颉调用约定调用，并将协程休眠原语直接降级为 `rt_sync.syncSleepNanos`（保留安全点状态点但省去 `CJ_MRT_Sleep` 的 `CalleeSavedStub` C 过渡桩）；涉及对象地址在移动式 GC 下重定位的 `Mutex` / `Monitor` / `Future` 操作仍走安全固定路径。
- **实测兼容性与吞吐一致性**：在 2,392 例核心 HLT `Runtime/` + `regression/` 测试集中，合入 7 个纯仓颉 ABI 包的 `libcangjie-runtime.so` 通过 **2,296 例（`95.99%`）**，相对 `v0.0.7` **零动态回归**并额外修复 **17 例**既有失败用例；在 38 项原生 `N=7` 交错基准测试中，挂载纯仓颉运行时动态库相对 `v0.0.7` 几何平均加速 **`1.129×`**（C++ 运行时对照臂为 `1.126×`），切换零额外吞吐损耗。

---

## 环境变量调优手册

所有 `cj*` 运行时环境变量均可在启动仓颉可执行程序前直接导出；也可在编译可执行程序时通过 [`--runtime-config <name>=<value>`](../Appendix/compile_options.md#--runtime-config-namevalue) 将默认配置直接写入二进制的 `RuntimeConfigEntryV1` 配置表（启动时通过 `CJ_MRT_CjRuntimeInitWithConfigV1` 加载）。当两者同时存在时，**运行时环境变量的优先级高于编译期内嵌默认值**。更多通用运维日志与 GWP-Asan 环境变量也可参阅 [runtime 环境变量使用手册](../Appendix/runtime_env.md)。

> **大小与时间单位语法**
>
> 大小类参数（如 `cjHeapSize`、`cjStackSize`）**必须携带单位**，支持 `KB` / `MB` / `GB`（大小写不敏感，如 `512MB`、`4GB`）。时间类参数（如 `cjBackupGCInterval`）支持 `ns` / `us` / `ms` / `s`。

### 1. 堆内存与物理页归还

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `cjHeapSize` | 系统内存 > 1 GB 时默认 `256MB`，否则 `64MB`（最小 `2MB`） | 托管堆硬上限（向上对齐至 ZGC Granule 大小）。生产服务建议根据容器内存配额显式设置，例如 `cjHeapSize=2GB`。 |
| `cjSoftMaxHeapSize` | 未设置时由动态软上限或 `cjHeapSize` 推导 | 堆软上限（不能超过 `cjHeapSize`）。ZGC 会尽量将内存占用控制在软上限以内，同时保留突发流量时临时扩展至 `cjHeapSize` 的缓冲空间。 |
| `cjDynamicSoftMaxHeapSize` | 默认开启（`1`） | 设为 `0` 或 `false` 可关闭动态软上限自动调节（当显式设置了 `cjSoftMaxHeapSize` 时自动失效）。 |
| `cjUncommit` | 开启（`1`） | 是否向操作系统归还空闲堆物理页。追求最低尾延迟且内存充裕的常驻服务或短时批处理任务可设为 `0`。 |
| `cjUncommitDelay` | 默认 300s | 空闲内存页保持多久后才触发归还给操作系统。 |
| `cjUseLargePages` | 关闭 | 是否尝试启用大页（Huge Pages）映射托管堆（Linux/macOS/Windows 均检查此开关；区域元数据默认关闭 THP 避免延迟抖动）。 |
| `cjHeapBacking` | 自动 | Linux 堆物理内存后端选择（如显式 `memfd` 或匿名映射）。 |
| `cjAllocateHeapAt` | 未设置 | Linux 上指定托管堆映射的挂载点路径（如大页文件系统路径）。 |
| `cjRegionSize` | Linux/macOS/Windows 默认 `64KB`，OHOS/Android 默认 `1024KB` | 区域大小配置，合法范围 `[系统页大小, 2048KB]`。 |
| `cjLocalRegionMaxSize` | 运行时默认 | Local Mode 单区域容量上限（仅在启用 [Local Mode](../local_mode/local_mode.md) 时相关）。 |

### 2. GC 并发线程与分代策略

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `cjParallelGCThreads` | 自动按核数推导 | 并行 STW 阶段使用的工作线程数（正整数）。 |
| `cjConcGCThreads` | 自动按核数推导 | 并发标记与并发转移阶段使用的最大工作线程数（正整数）。 |
| `cjYoungGCThreads` | 自动（动态模式等于 `ConcGCThreads`，静态模式约 `0.9 × ConcGCThreads`） | 年轻代并发回收线程数，须满足 `1 <= cjYoungGCThreads <= ConcGCThreads`。 |
| `cjOldGCThreads` | 自动 | 老年代并发回收线程数，须满足 `1 <= cjOldGCThreads <= ConcGCThreads`。 |
| `cjUseDynamicNumberOfGCThreads` | `1`（开启） | 是否动态按压力调整 GC 线程数；设为 `0` 切换为固定静态线程数。 |
| `cjMaxTenuringThreshold` | `15`（范围 `0..16`） | 对象从年轻代晋升至老年代的最大年龄阈值。 |
| `cjZTenuringThreshold` | `-1`（自动自适应，范围 `-1..15`） | 固定对象晋升年龄阈值；`-1` 表示由 ZGC 启发式自动选择。 |
| `cjBackupGCInterval` | `0`（禁用） | 定时兜底 Major GC 触发间隔（如 `30s`）；默认不启用定时 GC。 |

### 3. 协程调度与栈配置

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `cjProcessorNum` | 可用 CPU 逻辑核数 | `cjthread` 调度器最大并发处理器数，合法范围 `(0, 2 × CPU 核数]`。 |
| `cjStackSize` | Linux/Windows 默认 `128KB`；macOS/Android/OHOS 默认 `1024KB`；Sanitizer 下 `2048KB` | 单个 `cjthread` 轻量级协程栈大小，合法范围 `[64KB, 1GB]`（Windows 最小 `128KB`）。 |
| `CJ_SOF_SIZE` | 运行时默认 | 栈溢出检测阈值微调。 |
| `MRT_STACK_CHECK` | 默认 | 协程栈检查诊断开关。 |

---

## 停顿与内存诊断

### 开启 GC 阶段日志

通过 `MRT_GC_LOG=1` 可向标准错误流（`stderr`）输出结构化 ZGC 周期与阶段追踪日志（包含代别、触发原因、各 STW/并发阶段耗时与堆使用变化）：

```bash
MRT_GC_LOG=1 cjHeapSize=512MB ./my_service
```

若需更细粒度的运行时日志，可配合以下变量：

| 环境变量 | 说明 |
|---|---|
| `MRT_GC_LOG` | 设为非 `0`（如 `1`）启用实时 GC 周期日志输出至 `stderr`。 |
| `MRT_LOG_LEVEL` | 控制运行时日志级别（如 `v` / `d` / `i` / `w` / `e` / `f`）。 |
| `MRT_REPORT` | 指定运行时报告与日志输出文件路径（不设置时输出到控制台）。 |
| `MRT_LOG_FILE_SIZE` | 控制单个运行时日志文件大小上限。 |
| `DumpStackDepth` | 控制堆转储（Heap Dump）时采集的调用栈深度。 |

### 常见生产调优建议

1. **容器化部署显式配置 `cjHeapSize`**：将 `cjHeapSize` 设为容器内存限额的 `60%–75%`，留足原生栈、C FFI 分配与操作系统页缓存空间，避免触发容器 OOM Kill。
2. **低延迟服务配合 `cjSoftMaxHeapSize`**：例如设置 `cjHeapSize=4GB cjSoftMaxHeapSize=3GB`，既能在常规负载下保持较低内存占用，又能在流量突刺时避免 Allocation Stall（分配停顿）。
3. **高分配批处理关闭页归还**：对执行时间短（数秒至数分钟）且内存分配密集的 CLI / 编译类工具，设置 `cjUncommit=0` 并适当调大 `cjHeapSize` 可显著降低 `mmap`/`madvise` 系统调用开销。
4. **观测到 Allocation Stall 时**：优先通过 `MRT_GC_LOG=1` 检查堆上限是否过紧或并发回收线程是否不足，再适当调大 `cjHeapSize` 或 `cjConcGCThreads`。
