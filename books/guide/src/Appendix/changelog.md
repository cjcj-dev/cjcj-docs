# 版本变更日志 (`v0.0.1`–`v0.0.11`)

本页汇总 `cjcj` 历次公开发布的核心里程碑、关键改进与后续演进方向。完整构建产物与校验和可在 [GitHub Releases](https://github.com/cjcj-dev/cjcj/releases) 获取。

---

## `v0.0.11` 构建脚本与本地库

- **[cjpm 构建脚本](../../tools/cmd-tools/cjpm_build_script.html)**：`build.cj` 在宿主上执行，通过 `cjpm::` 指令向目标模块提供编译和链接参数。脚本可登记输入文件与环境变量，输入不变时复用上次成功的指令。
- **构建依赖与自举**：用 `[build-dependencies]` 声明脚本依赖，用 `links` 和 `metadata` 向直接使用者传递本地库信息。`--cjc`、`CJPM_CJC` 和 `CJC` 可单独选择编译目标模块的编译器，见[交叉编译与自举](../../tools/cmd-tools/cjpm_build_script.html#交叉编译与自举)。
- **[cjcj-libs 构建脚本库](../../tools/cmd-tools/cjcj_libs.html)**：提供环境读取与文件处理、C/C++ 编译、CMake 集成、系统库探测、目标解析、工具查找、参数拆分和简单 C 绑定生成示例。

---

## `v0.0.10`（2027-01-01）

`wasm32-js` 改由 JavaScript 直接驱动，接入方式类似 Go 的 `wasm_exec.js` 和 Emscripten 生成的脚本。编译器新增优化报告和 JSON 诊断 v2，增量编译可在导入包接口未变时提前结束依赖检查；同时基于 `cjcj-formal` 形式化验证闭环修复了编译器、LLVM Pass、运行时、标准库、扩展库与工具链的一批深层边界缺陷，并完成了全仓代码模块化拆分与仓颉惯用法重构。

- **WebAssembly**：生成的 `.mjs` 与浏览器编译器 SDK 直接提供原生 `cj.*` 宿主 ABI，`wasm32-js` 产物的 `wasi_snapshot_preview1` 导入数为 **0**。`wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3` 仍分别使用标准 WASI Preview 1、0.2、0.3 接口，详见 [Wasm32 开发指南](../compile_and_build/wasm32.md)。
- **编译器与工具链**：
  - [`--opt-remarks`](compile_options.md#--opt-remarkspath) 报告 CHIR 的优化决策及原因。[`--diagnostic-format=json`](compile_options.md#--diagnostic-formatdefaultnocolorjson-frontend) 保留原有字段，增加 UTF-8 字节范围、结构化修复建议和关联错误数。
  - [`.cjo` 增量编译](cjo_artifacts.md#增量编译的提前截止)分别记录签名与导出函数体的哈希，避免仅修改包内实现时重复分析下游依赖。
  - [`cjpm map`](../../tools/cmd-tools/cjpm_manual.html#map) 增加工作区文件索引，[`cjpm show`](../../tools/cmd-tools/cjpm_manual.html#show) 查询符号签名与可能的调用位置。[`cjlint --ratchet-diff`](../../tools/cmd-tools/cjlint_manual.html#增量检查) 支持按 Git 改动行筛选报告。
- **运行时与网络**：[Linux `io_uring`](../Net/net_overview.md) 支持按逻辑处理器分片（Per-P）、`SINGLE_ISSUER|DEFER_TASKRUN`、`SO_REUSEPORT` 和固定缓冲区注册。HTTP/1.1 按连接复用请求头解析缓冲区，预编码常用响应头。
- **标准库与扩展库**：`HashSet` 使用 16 路 SwissTable，按组比较控制字节。字符串查找和 JSON 转义用 SWAR 一次检查多个字节。`JsonTape` 支持直接读取扁平节点数组，`URL.parse` 可单趟解析路径与查询串。
- **跨平台修复与形式化验证加固**：
  - 按 32 位与 64 位目标的整数宽度、对象头大小和实际对齐要求生成代码，修复 `wasm32` 结构体复制时字段被清零的问题；浏览器编译器在连续编译时清理旧源码、临时 IR 和编译状态，失败后也能释放资源。
  - 修复 LLVM Pass 与后端多处边界问题：`CJSimpleRangeAnalysis` 在死块清理后使用 `WeakTrackingVH` 跟踪候选循环头并刷新 `LoopInfo`、`CJBarrierLowering` 校正 TypeInfo 槽位与 16 字节数组头、以及 `-O2` 常量/栈图降级边界。
  - 修复前端/语义/模块/CHIR 解释器（循环导入检测、重导出可见性隔离、递归值类型布局、多维数组秩、泛型约束与宏调用校验、BCHIR 链接与边界检查）、运行时（`io_uring` accept 重挂与关闭双重回收、锁依赖检查表 GC/复用、`TypeInfo` 容量归一化溢出）、标准库（`DateTime` 纳秒进位、`ArrayDeque`/`heapify`、WASI P2/P3 与 macOS 进程 shim）、扩展库（HTTP `Content-Length` 严格校验、X.509 EKU/SAN 失败封闭与 DER 规范编码、`GnuBase256`/Windows FILETIME 溢出、密码套件句柄泄漏）与工具链（TOML 解析、工作区重试、`cjlint` 锁规则）多处由形式化验证检出的缺陷。
  - 完成全仓大型源码文件模块化拆分（词法/语法、类型检查、CHIR 降级、闭包转换、Wasm/LLVM 发射、调度器、类型信息管理器、并行构建等）与仓颉惯用法重构，清理历史过程文档与遗留配置。

### 性能实测

下表列出各项优化在对应基准中的结果。倍数为优化前后耗时之比，百分比注明所测指标。

| 优化 | 测试场景 | 结果 |
|---|---|---:|
| [自举编译器静态 PGO](../compile_and_build/llvm23_opt.md#v0010-编译与代码生成优化) | 编译 `basic`、`utils`、`lex` 三个包，统计节省的时间比例 | **+5.43%** |
| [HTTP/1.1 零分配复用池](../Net/net_overview.md#http11-长连接复用v0010) | Keep-Alive 请求吞吐量 | **+47.2%** |
| [Flat JSON Tape](../../api/stdx/encoding/json/json_package_overview.html) | JSON 解析 | **4×** |
| SWAR JSON | 字符串与整数序列化 | **1.75–1.99×** |
| URL / Query 单趟扫描 | 解析带查询串的请求目标 | **1.71×** |
| SwissTable / SWAR | 集合与字符串操作 | 最高 **6.9×** |
| 有界下标循环版本化 | 按掩码计算下标并查表 | **1.83×** |
| 小整数幂特化 | 计算 `x ** 2 + x ** 3` | **1.20×** |

---

## `v0.0.9`（2026-12-31）

`v0.0.9` 统一了全部 11 个原生目标平台的 **M:N 轻线程调度器**与**原生异步网络栈**（Linux 默认共享边缘触发 `epoll` + 可选 `io_uring`、macOS/iOS `kqueue`、Windows 重叠 Winsock IOCP），正式开放 **`cjcj.plugin` 编译器插件体系**与 `cjpm` / `LSP` 集成，重写了 **`LSPServer` 的后台异步分析管线**，并将 Local Mode 对齐至最新官方规范 `feature/modal-type`。本版本同时全面移除了标准库对外部 `libboundscheck` 的依赖，大幅提升通用 HTTP/1.1 服务与真实 Web 框架吞吐并降低尾延迟，修复 #965 及一批编译器/运行时/标准库正确性问题，并回合了 53 笔上游仓库修复。

- **语言与规范**：
  - **Local Mode 对齐官方规范**：依据官方规范 `feature/modal-type` 更新借用与生命周期检查规则（详见 [局部内存管理](../local_mode/local_mode.md)）；修复宏展开过程中丢失 local mode 后缀与显式接收者的问题。
  - **`Extern` 互操作与内联汇编解析**：补齐 `Extern` 类型转换与动态操作的运行时降级支持；当作用域内存在用户自定义 `asm()` 函数时优先按普通函数调用解析，再回退至内联汇编语法；修复 `globalAsm` 符号引用与跨包序列化保留问题。
- **编译器插件（`cjcj.plugin`）**：
  - **`cjcj.plugin` 公开 SDK（Protocol v2 / ABI v1）**：开放 `on-parse`、`on-sema`、`on-chir-pre-opt`、`on-chir-post-opt` 多阶段插件接口、CHIR 改写能力与 `.cjo` 符号元数据持久化，支持原生动态库与沙箱化 WASI Wasm 模块（Wasm 宿主改为常驻进程复用）；详见 [编译器插件（`cjcj.plugin`）](../compile_and_build/compiler_plugin.md)。
  - **`cjpm` 声明式配置与产物清单**：在 `cjpm.toml` 中通过 `[compiler-plugins]` 引入 `path`/`git` 源码插件或 `artifact`/`wasm` 预编译产物，支持 `apply-to` 包通配与自定义选项；插件包设置 `output-type = "compiler-plugin"` 即可生成带 SHA-256 校验清单（`<artifact>.plugin.json`）的插件产物。
  - **编辑器联动**：`LSPServer` 支持运行编译器插件并直接展示诊断信息、QuickFix 修复建议与生成声明补全。
- **编译器优化、编译速度与正确性**：
  - **代码生成与运行性能**：按冷/热/常量分片对多 CGU 应用分级 LLVM 优化管线，引入 2 跳 CHIR 差分/区间证明消除冗余越界与溢出检查，并将 Wasm 陷阱点压缩为紧凑整数站点；扩大跨包热点泛型单态化范围、优化虚表与外层类型元数据访问、消除泛型返回 `Option<T>` 冗余堆装箱并扩大 3 指令 ZGC 读屏障内联覆盖；稳定开放 `--target-cpu`（含 `native` 与 `-mcpu`/`-march` 别名）、`--fwhole-program-devirt`（`--wpd`）ThinLTO 类/接口全程序去虚化、`--fprofile-sample-use`（AutoFDO）以及 `--basic-block-address-map` / `--emit-relocs` 等代码布局支持，并扩展 BCE、部分逃逸分析与冗余清零消除。
  - **编译速度与宏展开**：并行化语义检查、解糖、CHIR 翻译与优化、`.cjo` 导入以及逃逸分析等阶段；POSIX 平台宏展开引擎从 `fork` 切换为 `posix_spawn`，新增宏子进程异常/超时恢复与展开结果缓存。
  - **Wasm 与多平台 ABI 修复**：修复 `wasm32` 地址索引、读屏障降级、快速后端 UTF-8 `Rune` 编码、分配溢出检查与浏览器 JS 导出扫描（反引号标识符与 `@!` 注解），解决 MarkIt 等大型多包工程在 `wasm32-wasi`（`-O0`/`-O2`）下的编译与校验问题；修复 AArch64 栈图与调用约定、x86_64 SysV `i128`/`{i32, i32}`/单 `Bool`/`@C[packed]` ABI、`wasm32` 异常处理与 JSPI 栈切换问题；回合 15 笔上游编译器修复，并结合 `cjcj-formal`（TLA+ / CBMC / SMT / 5 平台机器码级 LLVM-MC 校验）修复多处前中后端边界缺陷。
- **运行时（`cjcj-runtime`）**：
  - **全平台统一 M:N 调度器**：Linux、macOS、iOS、Windows、Android 与 OHOS 全部默认运行 M:N 轻线程调度器，彻底移除历史 1:1 线程回退路径。
  - **原生异步 I/O 后端**：Linux 默认采用共享边缘触发 `epoll` 并新增可选的 `io_uring` 后端（`CJCJ_IO_URING=1`，配备 64 位 `(tag, gen, slot)` 防 ABA 多触发 `POLL_ADD` 与排空回收）；macOS/iOS 使用原生 `kqueue`；Windows 使用重叠 Winsock IOCP。
  - **调度器与并发 ZGC 优化**：改进空闲处理器释放、网络轮询协同、任务批量派发、唤醒合并与丢失唤醒恢复；新增空闲 `schmon` futex 自动撤防（静息 0% CPU）与确定性 cgroup/PSI 并发宽度控制器，修复 **#965**（128 并发 TCP 服务端异常退出）；并发 ZGC 新增挂起轻线程栈并发扫描、无锁对象迁移、O(1) 分级页缓存、256 MiB 堆高并发自适应共享 TLAB 回退，并修复预加载陈旧染色空指针自愈、弱引用 mark-bad 自愈、AArch64 remap 路由与退出序竞态。
  - **跨平台汇编统一减半与平台修复**：统一 x86_64 与 AArch64 的 ELF/Mach-O 单源汇编，将 5 平台重复的 17 个原子操作、BSS 根槽与钩子分发收敛为目标无关 LLVM IR（汇编总行数由 13,740 压减至 6,944，`-49.5%`，纳入 Linux LTO），消除 Darwin 宏方言漂移并引入 5 平台 `llvm-objdump` 守卫；修复 AArch64/Darwin 栈图扫描与跨页扩栈、非栈增长目标默认 M:N 轻线程栈容量与 `cjStackSize` 生效、Windows 原生 C 回调与异常展开、并发元数据加载、`wasm32` 异常展开与线程同步及 `rt_apply` 反射 ABI；新增 `CJCJ_GC_STRESS` 环境变量；回合 13 笔上游运行时修复。
- **标准库（`std.*`）与扩展库（`stdx.*`）**：
  - **移除外部 `libboundscheck` 依赖**：标准库以自包含实现替代外部安全缓冲库，构建产物不再动态链接或分发 `libboundscheck.so`；第三方依赖 `pcre2` 与 `cjbind` 切换至官方 GitHub 发布源。
  - **核心数据结构与网络零拷贝**：`std.collection.HashMap` 升级为 16 路 SWAR SwissTable SoA 布局（降低查找失配与 ZGC 扫描开销）；`String.==` 引入重叠字快路径；`std.net` 在 Linux、macOS/iOS 与 Windows 全部接入零拷贝直接 Socket 读写，Linux 与 macOS/iOS 启用 TCP 向量写（`writev`）；修复 `ConcurrentHashMap` 并发扩容死锁与 `entryView` 失效、`ThreadLocal` 探测链丢失、`ObjectPool` 无锁快路径、`Semaphore`/`ResourcePool`/`std.reflect`/`BufferedStream`/`Decimal`/`DateTime` 等边界问题，并回合 14 笔上游标准库修复。
  - **`stdx.net.http` / `stdx.net.tls` / `stdx.encoding.json`**：HTTP/1.1 请求解析与写出采用 256 字节 LUT + 64 位 `headerMask` 零拷贝单趟解析、按秒缓存 RFC 9110 `Date` 头、零分配双层时间轮（`TimerWheel`）、常用头快速索引、延迟头部 Map、小响应合并写出与 TCP 缓冲池化，并移除服务端 20k 连接上限；修复 HTTP/2 与 WebSocket 11 项问题；TLS 缓存 `SSL_CTX`、使用堆外 BIO 缓冲并启用 TLS 1.3 session ticket，加强 X.509 fail-closed 校检；JSON DOM 与流式解析引入 16 字节展开的 8 字节 SWAR 扫描器。
- **工具链升级**：
  - **`LSPServer` 重写异步分析管线**：引入非阻塞版本化语义快照与后台合并分析、每脏包单次编译与未改动包缓存复用、部分语义/宏错误恢复、工程依赖图复用、确定性宏展开缓存（`CJCJ_MACRO_PURE`）以及编译器插件实时诊断与 QuickFix 支持。
  - **`cjpm` / `cjlint` / `cjfmt` / `cjprof` / `hle`**：`cjpm` 新增 `[compiler-plugins]`、`output-type = "compiler-plugin"`、`cjpm map`（`--json`/`--cycles`/`--hotspots`）、并行重编译就绪队列并发上限与基于产物内容摘要的增量状态追踪；`cjlint` 新增 `G.TST.01..03` 测试质量规则与 `--ratchet-diff`（`--baseline`）增量门禁，支持 `asm()`/`globalAsm()`/`@CompilerPlugin`；`cjfmt` 改进多行插值、方法链续行、尾注释保留与 local mode 格式化；回合 11 笔上游修复。
- **实测 HTTP/1.1 性能参考**（AMD Ryzen 9 9950X3D 16C/32T，Linux WSL2 回环，默认 256 MiB 堆，3 轮交错中位数，错误数 0）：
  - 裸 `GET /helloworld`：`c=128 × 8t` 达 **`774,737 RPS`**（Go 1.26.3 的 `5.30×`，p99 `0.72 ms` vs `7.71 ms`）；`c=512 × 12t` 达 **`1,104,012 RPS`**（Go 1.26.3 的 `2.68×`，p99 `2.31 ms` vs `13.78 ms`）。
  - 动态变化请求（唯一 Query/Cookie/Auth/UA/动态头）：`c=128 × 8t` 达 **`901,984 RPS`**（Go 1.26.3 的 `7.00×`，p99 `0.51 ms` vs `9.19 ms`）；`c=512 × 8t` 达 **`924,521 RPS`**（`2.50×`）。
  - 零修改 `fountain/fdemo`：`c=128 × 8t` 达 **`463,901 RPS`**（`v0.0.8` 约 200k 的 `2.32×`，p99 `2.87 ms`）。
- **兼容性提示**：所有 11 个原生目标已统一运行 M:N 调度器并移除旧 1:1 线程回退构建配置；自定义部署脚本无需再分发 `libboundscheck.so`；Local Mode 语义检查已按官方规范收紧。
- **组件版本锚点**：`cjcj` `2247974750` · `cjcj-runtime` `414c05369f` · `cjcj-llvm` `15fa2e78cf`（LLVM 23.1.8）· `cangjie-runtime`（`stdlib/`）`931bcd90a4` · `cangjie-stdx` `653bf585dc` · `cjcj-tools` `6578cede96` · `cjcj-formal` `98e34b5bf9`。

---

## `v0.0.8`（2026-12-27）

在 `v0.0.7` 基础上完成**全平台零 C++ 纯仓颉自举运行时（`cjcj-runtime`）切换与直接仓颉调用约定（`--runtime-abi=cangjie`）**，发布**纯 ESM 浏览器端双模式 Wasm 编译器 SDK（`cjcj-v0.0.8-wasm32-js-browser-sdk.tar.gz`）**，新增 **WASI 0.3 异步组件目标（`wasm32-wasip3`，直连 `wasi:sockets@0.3.0` 与 `wasi:http@0.3.0`）**，引入 **仓颉内联汇编语法 `asm(...)` 与 `globalAsm(...)`、`--freestanding` 无运行时编译模式、`@RuntimeFn` 与 `--target-features`**，并通过 **40,955 例核心 HLT 测试集**与 **55 项 `N=7` 交错基准测试**验证。

- **中/英双语诊断与命令行国际化**：`cjc` 全量覆盖 1,064 条诊断与 221 项 `--help` 选项；全套 10 个工具与 LSP 支持 `locale` 的自动/手动切换。
- **工具链与主仓 v0.0.8 语法/目标全面对齐**：`lsp`、`cjlint`、`cjfmt`、`cjpm`、`cjhead`、`cjcompat` 支持内联汇编、`@RuntimeFn`、WASI 0.2/0.3 组件目标与新编译选项。

- **全平台零 C++ 纯仓颉自举运行时（`cjcj-runtime`）与直接仓颉 ABI**：
  - **100% 零 C/C++ 全目标纯仓颉运行时**：独立仓库 [`cjcj-runtime`](https://github.com/cjcj-dev/cjcj-runtime) 以 14 个纯仓颉 `--freestanding` 分层包（L0 `rt_asm` / `rt_sys` → L1 `rt_mem` / `rt_obj` / `rt_sync` → L2 `rt_zgc` / `rt_zgc_cycle` / `rt_eh` → L3 `rt_loader` / `rt_sched` / `rt_net` → L4 `rt_api` / `rt_diag` / `rt_wasm`，0 `.c`/`.cpp`/`.h`/`.hpp` 源码，0 C++ 修饰符号 `_Z*`）全面替代旧 C++ 运行时，覆盖全部 5 个宿主平台（`linux-x64`、`linux-aarch64`、`darwin-arm64`、`darwin-x64`、`windows-x64`）、移动端交叉目标（`android-aarch64`、`ohos-aarch64`/`x86_64`、`ios-aarch64`/`simulator`）与全部 Wasm32 单/多线程目标（`wasm32-wasi`、`wasm32-wasip2`、`wasm32-wasip3`、`wasm32-js`）；`cangjie-runtime` 仓库现仅提供标准库 `stdlib/` 源码。
  - **零 C++ 自举与直接仓颉 ABI（`--runtime-abi=cangjie`）**：由 `v0.0.7` seed 自举编译 `v0.0.8` 编译器后，直接以 `v0.0.8 cjc --freestanding` 全量编译纯仓颉运行时（ELF / Mach-O / PE 原生动态与静态库，导出纯仓颉 ABI 符号及对应 `modules/*.cjo` 接口文件）；编译器热路径、标准库 `std.net`（`rt_net`）与 `std.process`（`rt_api`）全面直连原生仓颉 ABI（彻底移除旧 socket C-ABI 别名），无需模拟 C++ ABI。
  - **纯仓颉并发 ZGC 性能全面超越旧 C++ 运行时**：通过 13 包全 LTO（`opt -O3`）、Linux `-Wl,-Bsymbolic-functions`（内部 PLT `454 → 0`）、1 指令 `initial-exec` ELF TLS、编译器内联 8 指令 TLAB（分配调用 `-99.61%`）、24B 小布局泛型拷贝屏障特化、无锁 `rt_loader` 查找缓存、零争用每线程 `rt_sync`、并发后台 ZGC 驱动与并行标记/迁移工作线程，在相同编译器二进制与交错 `N=3` 实测下，单线程 `std.core -j1 -O2` 达 **`7.23s`**（领先旧 C++ `7.40s`）、多线程 `std.unittest -O2` 达 **`12.31s`**（领先旧 C++ `14.51s` 达 **`+15.2%`**，CPU 耗时 `-21.6%` 且峰值 RSS 更低）。
  - **标准库前沿数据结构与热路径优化**：`std.collection`（`TreeMap` `1.24–4.27×` / RSS `-57%`、`TreeSet` `1.34–4.61×` / RSS `-42%`、`ArrayDeque.clear` `12.57×`）、`std.sort` & `std.core`（字符串排序 `53.4–58.5×`、浮点排序 `11.3–47.5×`、`lastIndexOf` 字节未命中 `26.1×`、UTF-8 校验 `7.05–7.81×`、`StringBuilder.toString` `7.77×`）、`std.convert` / `std.io` / `ConcurrentHashMap`（`UInt64.parse` `3.58×`、ASCII `readUntil` `16.89×`、修复 29 项既有 `Float32` 舍入与 NaN 缺陷）。
- **浏览器端双模式 Wasm 编译器 SDK 与全自动多栈 JSPI**：
  - **`cjcj-v0.0.8-wasm32-js-browser-sdk.tar.gz`**：纯 ESM 零 Node 依赖的 `cjc-browser-sdk.mjs`（附 `cjc-browser-sdk.d.ts` 与交互式 `playground.html`），支持 `WebAssembly.compileStreaming` 流式加载、带 SHA-256 清单校验的 `VirtualFileSystem`（预载 84 个 `wasm32_js_cjnative` 标准库 `.cjo`/`.a` 资产）与 Web Worker 超时沙箱执行（`compileAndRun`）。
  - **`fast` + `llvm` 双模式 100% 浏览器内编译**：同时内置单模块 `cjc-compiler.wasm`（`fast` `wasmemit` 直出 Wasm）以及 `lltext` → `llvm-wasm-backend.wasm`（Emscripten 编译的单目标 WebAssembly LLVM 23 `-O0`..`-O3`/`-Os`/`-Oz` + 全部 46 个仓颉专用 Pass + 内存 `wasm-ld` `lld::wasm::link`），无需任何服务端进程即可在浏览器内编译并运行包含 `std.collection.HashMap`、`std.sort` 与 `@JSExport` 的完整仓颉程序；内置 `detectFeatures()` / `resolveFlags('all')` 自动探测并支持 `--wasm-jspi`、`--experimental --wasm-stack-switching`、`--wasm-wide-arithmetic`、`--wasm-fp16`、`--wasm-tail-call`、`--wasm-relaxed-simd` 与 `--wasm-threads`。
  - **编译器自动多栈 JSPI 克隆**：启用 `--experimental --wasm-stack-switching` 时，编译器自动沿可挂起导出到可挂起导入的跨包及间接调用链克隆传递纤程 owner，并在运行时执行纤程栈边界检查与全导出入口守卫。
- **WASI 0.3 异步组件模型（`wasm32-wasip3`）与 0.3 网络栈**：
  - 新增 `--target=wasm32-wasip3`（及 `wasm32-unknown-wasip3`）、默认开启的 `--wasm-async` 以及 `@When[wasm32_wasip3]` 条件编译变量，支持 s33 值类型索引组件编码与 `wasm-tools validate` 校验，产出 `wasi:cli/run@0.3.0` 异步组件或 Reactor 组件。
  - 运行时基于 Component Model `waitable-set` 挂起调度 `Task`、`Future`、监视器等待、定时器与 `stream<u8>` / `future<u32>` 通道；内置 37 个 `std.*` 包与 25 个 `stdx.*` 包，其中 `std.net` 与 `stdx.net.http` 分别直连 **`wasi:sockets@0.3.0`** 与 **`wasi:http@0.3.0`**。
- **系统编程、裸机模式与底层代码生成**：
  - **内联汇编**：仓颉新增上下文关键字 `asm` 与 `globalAsm`，分别用于函数内的 `asm(...)` 表达式和包顶层的 `globalAsm(...)` 声明。支持 `x86_64` 与 `aarch64` 寄存器约束（`in`/`out`/`lateout`/`inout`/`inlateout`/`const`/`sym`、`clobber_abi`、`options(pure, nomem, readonly, preserves_flags, nostack, noreturn, att_syntax)`）。`asm(...)` 必须在 `unsafe` 上下文中使用。编译器会拒绝托管 GC 引用操作数，并跳过 `gc.statepoint` 包装。
  - **`--freestanding`、`@RuntimeFn`、裸指针原子内建与 `--target-features`**：新增 `--freestanding` 裸机无运行时编译模式（内存合成零运行时 `CType` / `CPointer` / `CFunc` / `VArray` / `CString` 核心面与 19 个 C11 裸指针原子/栅栏/`volatile` 内建，直出未修饰 `@C` 符号并省略全部运行时/标准库链接依赖）；新增 `@RuntimeFn` 函数体静态证明 `gc-leaf-function` 降级；新增稳定版 `--target-features <+feat,-feat,...>` 指令集特性控制。
- **全链路性能优化与实测验证（`N=7` 交错基准 & 40,955 例 HLT）**：
  - **标准库零 FFI 化、前端与中后端优化**：消除 `std.core` / `std.io` / `std.unicode` / `std.binary` / `std.objectpool` / `ArrayBlockingQueue` 高频 C-FFI 调用（栈上数值格式化、ASCII/UTF-8 零分配快路径、`@Frozen Thread.currentThread.id`、位打包 `AtomicUInt64` 队列槽位）及 `stdx` 编解码与 HTTP chunked 冗余拷贝；前端消除导入声明二次方排序与重复文件扫描；CHIR SROA 扩展至 `Option<T>`、嵌套结构体与聚合槽位，`std.math` 位操作直接降级为 LLVM 内建；LLVM 23 后端实现精确安全点区间内的被支配对象字段与数组元素 ZGC 屏障消除、基于 `CJFuncTable` 值的 WPD；ZGC 运行时采用单趟自旋退避 STW 握手同步并修复 `CJThreadStackSizeForLow` 精确命中 `sp == stackGuard` 边界的扩容翻倍逻辑；Wasm32 合并单函数阴影根栈帧 `alloca` 并缩减运行时静态 BSS。
  - **`N=7` 三臂交错基准实测（相对 `v0.0.7`）**：38 项原生基准综合几何平均 **`1.126×`**（`+12.6%`；挂载 `cjcj-runtime` 动态库为 **`1.129×`**）；其中 `std` 套件 **`1.206×–1.208×`**（`stringwriter` `3.11–3.17×` 且 RSS `-55%`、`unicode_rune` `2.72–3.55×` 且 RSS `-62%`、`objectpool` `2.01–2.13×`），`stdx` 套件 **`1.466×–1.508×`**（`hex_base64` `2.36–2.39×`、`url_form` `2.05–2.14×`、`http_chunked_small` `1.52–1.77×`、`json_dom` `1.32–1.39×`），原生分配吞吐 `r1_alloc_throughput` **`1.215×`**（RSS `-37%`）；6 个自举前端包（77,623 行）`cjpm -j 8` 冷编译速度 `-O0` **`1.270×`**（`115.7s` vs `146.9s`，峰值 RSS `-13.4%`）、`-O2` **`1.228×`**（`78.6s` vs `96.5s`）；Wasm32 `.wasm` 静态体积缩减 **`16.7%`**（`1.20×` 更小），初始线性内存缩减 **`29.6%`**（`19` 页 vs `27` 页）。
  - **40,955 例核心 HLT 一致性验证**：覆盖 `Runtime/` + `regression/`（2,392 例）、`API/std`（7,506 例）、`API/stdx`（2,070 例）、`compiler/cli`（571 例）与 `compiler/cjnative`（28,416 例，通过 28,023 例 = **`98.62%`**），总计通过 **39,087 例（`95.44%`）**，相对 `v0.0.7` **0 未修复回归**；7 包纯仓颉 ABI `libcangjie-runtime.so` 在 `Runtime/` + `regression/` 取得 **2,296 / 2,392（`95.99%`）** 通过率，额外修复 **+17 例** `v0.0.7` 既有失败用例。

---

## `v0.0.7`（2026-12-25）

在 `v0.0.6` 基础上正式引入 **WASI 0.2（`wasm32-wasip2`）与 WebAssembly Component Model 网络组件栈**，全面补齐 **`wasm32-js` 全局/属性宿主互操作、浏览器流式加载、多栈并发 JSPI 与无文件系统 `std.unittest`**，同步落地 **CHIR / Sema / LLVM 23 / ZGC / `cjthread` 全链路性能优化**，并完成 **编译器/运行时/标准库 25+ 项上游修复与 `cjcj-tools` 7 周集中回移**。

- **WASI 0.2 / Component Model（`wasm32-wasip2`）与网络栈**：
  - **组件编译与 WIT 集成**：新增 `--target=wasm32-wasip2`（及 `wasm32-unknown-wasip2`）与 `@When[wasm32_wasip2]` 条件编译变量，支持 `--wasm-wit`、`--wasm-world` 与 `--wasm-adapter`；采用标准 Wasm `try_table` 原生异常处理，驱动自动串联 `wasm-ld`、WIT 嵌入、Preview 1 Command/Reactor 适配封装、`wasm-tools validate`（含 Command 组件 `wasi:cli/run` 导出校验）与原子发布，并拒绝将组件输出写入 WIT 输入目录内部。
  - **37 个 `std.*` 包与 25 个 `stdx.*` 包**：`wasm32-wasip2` 标准库新增基于 `wasi:sockets` 的 **`std.net`**（支持 TCP/UDP 套接字、IPv6 scope ID 保留与有界 TCP 写入）；`stdx` 扩展库新增 **`stdx.net`** 与基于 `wasi:http/outgoing-handler` 的 **`stdx.net.http`** 客户端（支持宿主托管 HTTP/HTTPS、流式回压、提前响应处理与读写超时控制）。
- **`wasm32-js` 完整宿主互操作、多栈并发 JSPI 与 35 个 `std.*` 包**：
  - **`@JS[global / property / getter / setter]` 全量落地**：完成从宿主全局对象 `globalThis` 及点分路径（如 `@JS[global: "Math"]`）直接导入函数、类、接口与变量，以及将外部函数、变量和 `@JS foreign` 类/接口成员映射为宿主对象属性读写，严格拦截 JS 保留字、`eval` 与原型链属性名。
  - **浏览器 `compileStreaming`、打包器安全适配器与新增 Wasm 选项**：新增 `--wasm-jspi`、`--wasm-wide-arithmetic`、`--wasm-fp16` 与实验性 `--wasm-stack-switching`（配 `@When[wasm_stack_switching]`）；`.mjs` 适配器支持 `WebAssembly.compileStreaming`（克隆响应单次请求回退）、Vite / Webpack 友好的静态相对 provider 导入与 `new URL(..., import.meta.url)` 资源解析，并修复带标签 Worker 线程异步 `join` 完成同步。
  - **每纤程多栈并发 JSPI 运行时隔离**：`cangjie-runtime` 新增每纤程独立 1 MiB 线性栈（栈底 4 KiB 哨兵保护区、`cjw_jspi_entry` / `cjw_jspi_fiber_call` / `cjw_reactor_fiber_call` 归属校验、挂起上下文根注册表 `cjw_trace_contexts` 与每 Worker `CJ_MCC_ExclusiveScope` 深度计数及终结器暂停保护），安全支撑重叠异步 JSPI 挂起与宿主重入。
  - **无文件系统 `std.unittest`**：`wasm32-js` 标准库扩展至 **35 个 `std.*` 包**，支持纯内存进程内执行 `--test` 单元测试套件与基准测试。
- **编译器中端（CHIR / CodeGen）与前端编译期性能优化**：
  - **CHIR 与指令降级**：支持普通类与具体泛型类（如 `Box<Int64>`）的 CHIR SROA 标量化替换（消除无 `~init()` 可见类层次上的冗余 `REGISTER_FINALIZER`）；`-O1+` 将非逃逸直接调用闭包的捕获变量提升为函数参数以省去环境类堆分配；为不可变 `class` `let` 标量字段生成 `!cj.final` 元数据并在 `-O2+` 执行跨调用 CSE 与故障安全循环外提（`CJFinalFieldCSEPass`）；新增 `CJEndianLoadOpt` 内联 `std.binary` 大小端读取快路径并合并连续小端字节加载树（配合 `std.binary` 按位宽特化的 `@Frozen` 跨包内联）、`64×64→128` 单乘法宽乘降级与混合位宽 `Bool` 槽位提升。
  - **并行 Sema、CJO 延迟加载与自适应模块切分**：通过 `BodyField` 隔离局部模态写操作，解除 Local Mode 函数体串行回退并启用两级无锁只读快照 `CandidateSignatureCache`；`.cjo` 新增 `FuncBody.always` 按需门控函数体延迟加载，并以写时复制（COW）共享 Sema 导入映射表消除双重深拷贝；重构 `-O2`（最高 24 分片）与非增量 `-O0`/`-O1`（最高 16 分片）单调工作量自适应 LLVM 模块切分及 LPT 调度，外部 `opt` 同步透传 `--target-cpu`。
- **分代并发 ZGC 运行时与 LLVM 23 / LLD 优化**：
  - **ZGC 与 `cjthread`**：`StackMap` 改为单次二分查找 `FindRow` 且栈水位线原地遍历位图（消除堆 `vector` 拷贝）；统一线程握手等待循环 `WaitForCompletion`（`HandshakeSpinYield` 自适应自旋退避并即时移除已完成目标）；新建泛型 `TypeInfo` 改用每实例 `IsSuperReady` 发布标志而不再冲刷全局查找缓存，并修复并发初始化下 `TypeInfo::mTableDesc` 的 TOCTOU 竞态与 acquire/release 内存序（`GetInitializedMTableDesc`）；新 TLAB 改为按 **8 KiB 步进式渐进清零**（分离 `end` 与 `hardEnd`）；`cjthread` 跨 carrier 复用时保留 **256 KiB** 以内的已扩容协程栈，消除高频 `mprotect` / `madvise` 系统调用与 `mmap` 锁争用。
  - **LLVM 23 与 LLD**：ELF V3 `cjmeta_funcmap3` 改用关联宿主函数符号的 **`SHF_LINK_ORDER`**（并在 LLD `--icf` 与 `-r` 部分链接中保留映射关系），使 `--gc-sections` 可连同栈图与方法元数据一并回收未引用托管函数；`PassBuilder.h` 零侵入暴露 `ThinLTOImportSummary` / `LTOExportSummary` 供 LTO 插件读取；GC 访问内建标记 `willreturn`（保留安全点根槽、`volatile cj.memset` 与循环内弱引用读取语义），冷函数改用紧凑 GC 屏障调用，并缩短 AArch64（`ldp`）/ X86（内存操作数比较）TLAB 快路径。
- **25+ 项上游修复同步与 `cjcj-tools` 7 周回移**：
  - **编译器、运行时与标准库**：同步括号包裹 `(this)`/`(super)` 接收者解包与非虚调用保持、父类接口扩展继承、`mut` 方法/属性重写与密封类型别名检查、纯抽象槽位 `null` 外部类型函数、`ArenaConstEval` 元组工作表求值修复、GCTib 位图尺寸与类型实参计数防截断、OOM 后线程快照中止、含 `NaN` 浮点数组排序防死循环、反射接收者 GC 根保护、子进程文件描述符关闭、`std.fs` 符号链接越界防护及 `stdx.net.tls` 对端证书链释放。
  - **`cjcj-tools` 集中加固**：回移近 7 周上游修复，涵盖 `cjpm` 锁文件与模块/可执行文件名校验、Git 引用校验与子进程环境隔离、`cjpm run --name` 组织名支持、覆盖率文件保留、`hle` 升级 `cjbind` 至 `v0.4.0`（含下载校验及文件名/匿名属性名净化）、`cjprof` 采样参数校验以及 Windows 下版本化 `libLLVM-Foundation` 动态库自动匹配。
- **组件版本锚点**：`cjcj` `c4ec2b9e09` · `cjcj-llvm` `3c365f026d`（LLVM 23.1.8）· `cangjie-runtime` `d346809d2b` · `cangjie-stdx` `dc6c818715` · `cangjie-compiler`（CJDB / LLDB 23）`29652e3e6f` · `cjcj-tools` `0eadfb05d9`。

---

## `v0.0.6`（2026-12-24）

在 `v0.0.5` 基础上迎来 **WebAssembly (Wasm32) 标准库与 `stdx` 生态全面扩展**，同步落地 **Local Mode 与 CHIR SROA 修复**、**驱动 / LTO / Mach-O dSYM / Windows UTF-16 加固**、**`@NoStackGrow` 与 GC 根/栈图精确化**，以及**编译期与运行期代码生成性能优化**。

- **WebAssembly (Wasm32) 全面扩展**：
  - **`wasm32-wasi` 扩展至 36 个 `std.*` 包**：新增 `std.collection.concurrent`、`std.concurrent`、`std.objectpool`、`std.database`、`std.database.sql`、`std.ref`（ZGC 对齐 `WeakRef` 清理）、`std.runtime`（真实 GC / 堆 / 线程统计）、`std.regex`（静态纯 C PCRE2）与进程内 `@Test` 运行器 `std.unittest`；同步补齐 WASI `std.env` 目录 API 与 Wasm SIMD128 字符串加速。
  - **`wasm32-js` 扩展至 34 个 `std.*` 包并正式随包分发**：全部三个 `*-wasm` 发行 SDK（`linux-x64-wasm`、`darwin-arm64-wasm`、`win32-x64-wasm`）现均同时内置 `wasm32-wasi` 与 `wasm32-js`。
  - **新增独立 `cjcj-stdx-<version>-wasm.zip`**：提供 **23 个 `wasm32-wasi`** 与 **20 个 `wasm32-js`** `stdx.*` 包，包含纯 C99 `stdx.crypto.digest`（MD5 / SHA-1 / SHA-224 / SHA-256 / SHA-384 / SHA-512 / SM3 / HMAC）、纯 C99 `stdx.crypto.crypto`（`SecureRandom` + 国密 `SM4` ECB/CBC/CTR/OFB/CFB128/GCM）、内置静态 zlib 的 `stdx.compress.zlib`，以及 JSON / 编解码 / 序列化 / 日志 / `stdx.effect` / `stdx.actors` / `stdx.unittest` 与 WASI 专属 `stdx.unittest.data` / `stdx.compress.tar` / `stdx.compress`。
  - **Wasm32 运行时与工具链加固**：实现真实 post-STW `~init()` 终结器（ZGC 对齐 `WeakRef` 清理顺序 + 多线程锁保护排空）、OOM 兜底回收（last-ditch GC）、JSPI 上下文切换与重叠挂起守卫、静态泛型 `TypeInfo` 初始化与类型查询补齐、全部 LLVM Pass 适配 Wasm32 8 字节对象头修复 `-O2` 问题、迁移至标准 POSIX `clock_nanosleep` / `getentropy`，并兼容新版 WASI SDK 的 `lib/wasm32-wasip1{,-threads}` sysroot 查找路径。
- **Local Mode 与 CHIR SROA 修复**：
  - 成员调用接收者继承所选方法模态，修复省略 `this @local?` 默认参数时异常抛出的问题；对非 `Copyable` 值装箱至泛型大小 `@local?` 参数时自动开启调用方局部区域。
  - 完善闭包隐式/显式捕获 `this` 的逃逸检查，支持 `@local!` 槽位中的 `b?.x` 操作数与嵌套枚举构造器，并修复 CHIR SROA 插入表达式后的位置表同步缺陷。
- **Driver / LTO / Mach-O dSYM / Windows UTF-16 修复**：
  - MinGW 与 Mach-O 静态库在同时编译 `.cj` 源码时正确归档用户传入的 `.o` / `.a` 输入；ELF LTO 插件路径按宿主平台统一推导。
  - LTO post-link 管线正确传递优化级别，ThinLTO 运行独立管线并支持 `-Os` / `-Oz`；Wasm 目标对象输出采用单分区并跳过不支持 Wasm 的 `llvm-objcopy` 符号本地化。
  - 修复 `-g --strip-all` 下 Mach-O 临时未裁剪产物文件名，确保 `dsymutil` 生成匹配的 `.dSYM`；Windows 改用 `CreateProcessW`（UTF-16）启动外部工具与宏服务器，消除代码页依赖。
- **安全点、GC 根降级与运行时信号加固**：
  - 将 `@NoStackGrow` 独立降级为 `cj-no-stack-grow` 属性，与 `gc-leaf-function` 解耦；对 `native-interface-fn` 豁免返回轮询与栈溢出检查。
  - 补全 GC 根追踪边界（聚合体 load、`atomicrmw` / `cmpxchg`、裸/嵌套数组 alloca、跨安全点与原生/间接调用的 SSA 聚合体标量重定位），并对不可追踪指针形态 fail-closed 报错；LLVM `StackMaps` 精确过滤原生指针数组 alloca。
  - 运行时（含 OHOS）`SignalManager` 采用 release/acquire 语义发布 profile dump 信号处理器，并为每个调度 carrier 线程安装独立 `sigaltstack`。
- **编译期与运行期 / 代码生成性能优化**：
  - **编译期**：新增 `ArenaMethodIndex` 在并行降级期间按所属类型/名称/参数个数索引 CHIR 方法；引入 `DefMethodBuilder` 按属主批量发布定义方法避免反复拷贝；缓存 `.cjo` 查找结果（含未命中）；优化 Sema `TypeManager` 占位符作用域批量回收与无占位符类型快路径。
  - **运行期 / 代码生成**：兼容的原生无引用结构体拷贝提前降级为 `llvm.memcpy` 以释放 SROA 潜力；`std.binary` 字节序交换直接降级为 `llvm.bswap`；晚期去虚化（late devirtualization）仅对被修改函数体执行带优化级别的 CHIR 清理；进程内优化器完整遵循 `--target-cpu` 对应的目标微架构模型（同时保留本机特性并消除重复 `target-features`）。
- **组件版本锚点**：`cjcj-llvm` `0cf241f598`（LLVM 23.1.8）· `cangjie-runtime` `e30a94e19e` · `cangjie-stdx` `db36dc3474` · `cangjie-compiler`（CJDB / LLDB 23）`29652e3e6f` · `cjcj-tools` `b2d81e3985`。

---

## `v0.0.5`（2026-12-24）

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

1. **编译器插件生态与工具链协同**：持续扩展 `cjcj.plugin` IR 改写原语与跨包增量粒度，完善 `LSPServer` 的跨文件重构、宏诊断体验与多平台工具链覆盖。
2. **原生异步 I/O 与高并发 ZGC 深度优化**：继续打磨 Linux `io_uring` 与跨平台 M:N 调度器在多核高连接密度下的尾延迟表现，推进 ZGC 并发标记/转移与自适应堆伸缩策略。
3. **WASI 0.3 服务端组件与浏览器编译器 SDK**：跟进 WASI 0.3 `wasi:http/incoming-handler` 服务端世界与引擎级组件栈切换，优化纯仓颉 `rt_wasm` 回收热路径与浏览器端增量 `.cjo` 缓存。
4. **代码生成与形式化验证闭环**：深化跨模块 ThinLTO / PGO / AutoFDO 与代码布局优化，持续扩大 `cjcj-formal` 对编译器语义、优化 Pass 与运行时并发协议的形式化验证覆盖面。
