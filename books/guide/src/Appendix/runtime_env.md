# runtime 环境变量使用手册

本节介绍仓颉运行时（`runtime`）提供的环境变量、异步 I/O 开关、运维日志与 GWP-Asan 内存检测配置。

原生平台默认运行分代并发 ZGC 与全平台统一 M:N 轻线程调度器；关于完整的 ZGC 堆上限、软上限、物理页归还与并发回收线程调优参数（`cjSoftMaxHeapSize`、`cjDynamicSoftMaxHeapSize`、`cjUncommit`、`cjUncommitDelay`、`cjUseLargePages`、`cjHeapBacking`、`cjAllocateHeapAt`、`cjParallelGCThreads`、`cjConcGCThreads`、`cjYoungGCThreads`、`cjOldGCThreads`、`cjUseDynamicNumberOfGCThreads`、`cjMaxTenuringThreshold`、`cjZTenuringThreshold` 与 `MRT_GC_LOG`），请同时参阅 [分代并发 ZGC 运行时](../concurrency/zgc_runtime.md#环境变量调优手册)。若希望将运行时默认配置直接内嵌到可执行文件中，可在编译阶段使用 [`--runtime-config <name>=<value>`](compile_options.md#--runtime-config-namevalue)（运行时环境变量仍具有更高优先级）。面向 WebAssembly 目标的 GC 调优与诊断变量（`CJ_WASM_GOGC`、`CJ_WASM_GC_STATS`、`CJ_WASM_GC_VERIFY` 等）见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md#wasm32-gc-环境变量)。

在 Linux shell 与 macOS shell 中，可以使用以下方式设置仓颉运行时提供的环境变量：

```shell
$ export VARIABLE=value
```

在 Windows cmd 中，可以使用以下方式设置仓颉运行时提供的环境变量：

```shell
> set VARIABLE=value
```

本节后续的示例均为 Linux shell 中的设置方式，若与运行平台不符，请根据运行平台选择合适的环境变量设置方式。

## runtime 初始化可选配置

注意：

1. 所有整型参数为 Int64 类型，浮点型参数为 Float64 类型;
2. 所有参数如果未显式规定最大值，默认隐式最大值为该类型最大值;
3. 所有参数若超出范围则设置无效，自动使用默认值。
4. 所有参数在 OpenHarmony 平台下均无效，Android 平台下仓颉运行时使用默认值。

### `cjHeapSize`

指定仓颉堆的最大值，支持单位为 kb（KB）、mb（MB）、gb（GB），支持设置范围为[4MB, 系统物理内存]，超出范围的设置无效，仍旧使用默认值。若物理内存低于 1GB，默认值为 64MB，否则为 256MB。OpenHarmony 和 Android 平台支持的最小配置值为 64MB，指定小于此值时使用默认值。

例如：

```shell
export cjHeapSize=4GB
```

### `cjRegionSize`

指定 region 分配器 thread local buffer 的大小，支持单位为 kb（KB）、mb（MB）、gb（GB），支持设置范围为[4kb, 2048kb]，超出范围的设置无效，仍旧使用默认值。默认值为 64KB。macOS 平台支持的最小配置值为 16KB，指定小于此值时使用默认值。

例如：

```shell
export cjRegionSize=1024kb
```

### `cjLargeThresholdSize`

需要大量连续内存空间的对象（例如长数组）称为大对象。堆内频繁分配大对象可能导致堆内连续空间不足，从而触发堆溢出问题。通过增加大对象的最大值，可以提升堆内空间的连续性。

在仓颉语言中，大对象的阈值为 `cjLargeThresholdSize` 和 `cjRegionSize` 的较小者。`cjLargeThresholdSize` 支持的单位有 kb（KB）、mb（MB）、gb（GB），支持的范围是 [4KB, 2048KB]，超出范围的设置无效，仍旧使用默认值。默认值为 32KB。

> **说明：**
>
> 较大的大对象阈值可能影响程序性能，开发者可根据实际情况设置。

例如：

```shell
export cjLargeThresholdSize=1024kb
```

### `cjBackupGCInterval`

指定定时兜底 Major GC（backup GC）的触发间隔，支持单位为 `s`、`ms`、`us`、`ns`，推荐单位为秒（`s`）。在分代并发 ZGC 下默认值为 `0`（禁用）；设为正值后，若运行时在该时间间隔内未触发 GC，则主动触发一次兜底回收。

例如：

```shell
export cjBackupGCInterval=30s
```

### `cjProcessorNum`

指定仓颉线程的最大并发数，支持设置范围为 (0, CPU 核数 * 2]，超出范围的设置无效，仍旧使用默认值。调用系统 API 获取 cpu 核数，若成功默认值为 cpu 核数，否则默认值为 8。

例如：

```shell
export cjProcessorNum=2
```

### `cjStackSize`

指定仓颉轻线程（`cjthread`）的栈大小，支持单位为 `kb`（`KB`）、`mb`（`MB`）、`gb`（`GB`），超出范围的设置无效并回退默认值。全部原生平台均运行统一 M:N 轻线程调度器：支持动态扩栈的目标从较小的初始栈按需增长，不支持扩栈的目标（macOS、iOS、Android、OHOS）默认分配 8 MiB 按需分页槽且同样遵循 `cjStackSize` 配置。如需直接以纯整数 KiB 覆盖初始栈大小，也可设置 `CJCJ_COSTACK_KB`。

例如：

```shell
export cjStackSize=256KB
```

### 传统堆水线 GC 兼容参数

以下参数源于传统堆水线回收器模型，在默认分代并发 ZGC 运行时下仅作兼容保留。

#### `cjExemptionThreshold`

指定存活 region 的水线值，取值 (0,1]，该值与 region 的大小相乘，若 region 中存活对象的大小大于相乘后的值，则该 region 不会被回收（其中死亡对象继续占用内存）。超出范围的设置无效，仍旧使用默认值 0.8。

```shell
export cjExemptionThreshold=0.8
```

#### `cjHeapUtilization`

指定仓颉堆的利用率，取值 (0, 1]，默认值为 0.8。

```shell
export cjHeapUtilization=0.8
```

#### `cjHeapGrowth`

指定仓颉堆的增长率，取值必须大于 0，增长率按 `1 + cjHeapGrowth` 计算，默认值为 0.15。

```shell
export cjHeapGrowth=0.15
```

#### `cjAllocationRate`

指定对象分配速率参考值，单位为 MB/s，必须大于 0，默认值为 10240。

```shell
export cjAllocationRate=10240
```

#### `cjAllocationWaitTime`

指定对象分配等待时间参考值，必须大于 0，支持单位为 `s`、`ms`、`us`、`ns`，默认值为 `1000ns`。

```shell
export cjAllocationWaitTime=1000ns
```

#### `cjGCThreshold`

指定堆的参考水线值，支持单位为 `kb`（`KB`）、`mb`（`MB`）、`gb`（`GB`），默认值为堆大小。

```shell
export cjGCThreshold=20480KB
```

#### `cjGarbageThreshold`

指定 region 死亡对象比例候选阈值，取值区间 `[0.0, 1.0]`，默认值为 0.5。

```shell
export cjGarbageThreshold=0.5
```

#### `cjGCInterval`

指定两次 GC 的最小间隔时间，必须大于 0，支持单位为 `s`、`ms`、`us`、`ns`，默认值为 `150ms`。

```shell
export cjGCInterval=150ms
```

### 异步 I/O 与排错开关

#### `CJCJ_IO_URING`

仅在 Linux（非 Android / OHOS）平台生效，控制原生网络栈是否启用 `io_uring` 后端：

- 未设置或设为 `0`：默认使用共享边缘触发 `epoll` 后端；
- 设为 `1`：启动时探测内核支持的 `io_uring` 模式和缓冲区注册能力。若内核不支持 `io_uring` 或 `seccomp` 禁止创建环，运行时回退至 `epoll`。分片和固定缓冲区的使用条件见[网络编程概述](../Net/net_overview.md#linux-上的-per-p-io_uring)。

```shell
export CJCJ_IO_URING=1
```

#### `CJCJ_COSTACK_KB` 与 `CJCJ_STACK_GUARD`

- `CJCJ_COSTACK_KB`：以纯整数 KiB 指定 M:N 轻线程的初始栈容量（优先级高于 `cjStackSize`）。
- `CJCJ_STACK_GUARD`：设为 `1` 时为轻线程栈启用硬件保护页并预留 64 KiB 溢出缓冲。

#### `CJCJ_GC_STRESS` 与 `CJCJ_POISON_SLAB`

- `CJCJ_GC_STRESS`：设为正整数（如 `1`）时以高频率主动触发 ZGC 周期，用于并发 GC、写屏障与栈图压力测试（请勿在生产服务中开启）。
- `CJCJ_POISON_SLAB`：设为正整数（如 `1`）时对归还后的运行时 slab 写入填充模式，辅助排查复用内存边界问题。

```shell
export CJCJ_GC_STRESS=1
```

### 运维日志可选配置

#### `MRT_LOG_FILE_SIZE`

指定 runtime 运维日志的文件大小，默认值为 10 MB，支持单位为 kb（KB）、mb（MB）、gb（GB），设置值需大于 0。

日志大小超过该值时，会重新回到日志开头进行打印。

最终生成日志大小略大于 MRT_LOG_FILE_SIZE。

例如：

```shell
export MRT_LOG_FILE_SIZE=100kb
```

#### `MRT_LOG_PATH`

指定 runtime 运维日志的输出路径，若该环境变量未设置或路径设置失败，则运维日志默认打印到 stdout（标准输出）或 stderr（标准错误）中。

例如：

```shell
export MRT_LOG_PATH=/home/cangjie/runtime/runtime_log.txt
```

#### `MRT_LOG_LEVEL`

指定 runtime 运维日志的最小输出级别，大于等于这个级别的日志会被打印，默认值为 e，支持设置值为[v|d|i|w|e|f|s]。v（VERBOSE）、d（DEBUGY）、i（INFO）、w（WARNING）、e（ERROR）、f（FATAL）、s（FATAL_WITHOUT_ABORT）。

例如：

```shell
export MRT_LOG_LEVEL=v
```

#### `MRT_REPORT`

指定 runtime GC 日志的输出路径，若该环境变量未设置或路径设置失败，该日志默认不打印。

例如：

```shell
export MRT_REPORT=/home/cangjie/runtime/gc_log.txt
```

#### `MRT_LOG_CJTHREAD`

指定 cjthread 日志的输出路径，若该环境变量未设置或路径设置失败，该日志默认不打印。

例如：

```shell
export MRT_LOG_CJTHREAD=/home/cangjie/runtime/cjthread_log.txt
```

#### `cjHeapDumpOnOOM`

指定是否要在发生堆溢出后输出堆快照文件，默认不开启。支持设置值为[on|off]，设定为 on 时开启功能，设定 off 或者其他值不开启功能。

例如：

```shell
export cjHeapDumpOnOOM=on
```

#### `cjHeapDumpLog`

指定输出堆快照文件的路径。注意指定的路径必须存在，且应用执行者对其具有读写权限。如果不指定，堆快照文件将输出到当前执行目录。

例如：

```shell
export cjHeapDumpLog=/home/cangjie
```

### 运行环境可选配置

#### `MRT_STACK_CHECK`

开启 native stack overflow 检查，默认不开启，支持设置值为 1、true、TRUE 开启功能。

例如：

```shell
export MRT_STACK_CHECK=true
```

#### `CJ_SOF_SIZE`

当 StackOverflowError 发生时，将自动进行异常栈折叠方便用户阅读，折叠后栈帧层数默认值是 32。可以通过配置此环境变量控制折叠栈长度，支持设置为 int 范围内的整数。
CJ_SOF_SIZE = 0，打印所有调用栈；
CJ_SOF_SIZE < 0，从栈底开始打印环境变量配置层数；
CJ_SOF_SIZE > 0，从栈顶开始打印环境变量配置层数；
CJ_SOF_SIZE 未配置，默认打印栈顶开始 32 层调用栈；

例如：

```shell
export CJ_SOF_SIZE=30
```

### 仓颉 GWP-Asan 内存安全检测

在仓颉与 C 代码互操作的过程中，可能出现一些仓颉堆内存安全问题。仓颉 GWP-Asan 提供了一种内存安全检测功能。它可以在仓颉程序运行过程中检测代码是否存在仓颉堆内存安全问题。GWP-Asan 通过对仓颉语言标准库提供的 acquireArrayRawData 和 releaseArrayRawData 接口（参见《仓颉编程语言库 API 文档》std.core 包一节）进行采样，并记录对比采样对象前后内存的 Canary 数据，从而检测仓颉与 C 语言互操作过程中是否出现了仓颉堆内存安全问题。

仓颉 GWP-Asan 是一种基于采样的检测工具，可以通过设置不同的值来调整采样频率，以平衡性能影响和检测覆盖率。在默认或更低采样频率下，CPU 性能损失和额外的内存占用极低。

> **说明：**
>
> 仓颉 GWP-Asan 内存安全检测仅支持 Linux 和 HarmonyOS 操作系统。

#### cjEnableGwpAsan

仓颉 GWP-Asan 内存安全检测功能默认关闭。通过将环境变量 `cjEnableGwpAsan` 设置为 `1`、`true` 或 `TRUE` 可以开启该功能。Linux 下设置参考如下：

```shell
export cjEnableGwpAsan=true
```

#### cjGwpAsanSampleRate

在仓颉 GWP-Asan 内存安全检测功能开启状态下，通过环境变量 `cjGwpAsanSampleRate` 设置采样频率。`cjGwpAsanSampleRate` 支持设置为 32 位整形数值范围内的正整数，即 $(0, 2^{31} - 1]$ 。默认值为 5000，即每 5000 次 acquireArrayRawData 接口调用，进行一次采样。Linux 设置参考如下：

```shell
export cjGwpAsanSampleRate=1000
```

> **说明：**
>
> 仓颉 GWP-Asan 内存安全检测中，采样会影响性能。采样率越高，对性能影响越大，能检出更多的问题；采样率越低，其对性能影响越小，能检出更少的问题。请根据实际情况设置采样率。

#### cjGwpAsanHelp

通过环境变量 `cjGwpAsanHelp` 可以设置是否在控制台输出 GWP-Asan 帮助信息。默认不开启。`cjGwpAsanHelp` 设置为`1`、`true` 或 `TRUE` 时，表示在控制台输出帮助信息。Linux 设置参考如下：

```shell
export cjGwpAsanHelp=true
```

#### 约束限制

- 仓颉 GWP-Asan 是一种基于采样的内存检查工具，内存越界问题可能无法完全检出。
- 仓颉 GWP-Asan 对仓颉堆内存的越界检测范围有限，无法检测内存读越界访问，仅能检测部分写越界访问：向前写越界 8 字节以内；向后写越界到尾部的填充区域（根据数组对象长度的不同，填充区域可能为 0-7 字节）。

#### 异常检测类型

**堆内存写越界**

堆内存写越界指的是，指针实际访问的内存长度超过了数组申请的长度，造成仓颉堆内存写越界。

1. 向前越界

    向前越界数组时，runtime 会报告 Head canary 检测失败，使用 `array[-1]` 表示。例如：

    <!-- compile -->

    ```cangjie
    unsafe {
        var array = Array<UInt8>(4, repeat: 1)
        var cp = acquireArrayRawData<UInt8>(array)
        cp.pointer.write(-1, 2)
        releaseArrayRawData(cp)
    }
    ```

    对应的错误报告如下：

    ```text
    2025-05-22 10:57:13.432786 41217 F Gwp-Asan sanity check failed on raw array addr 0x7f7c887368
    2025-05-22 10:57:13.432863 41217 F Head canary (array[-1]) mismatch: expect: 0x4, actual: 0x200000000000004
    2025-05-22 10:57:13.432878 41217 F Gwp-Asan Aborted.
    ```

2. 向后越界

    向后越界数组时，runtime 会报告 Tail canary 检测失败，并给出相对该数组（`array`）的位置。例如：

    <!-- compile -->

    ```cangjie
    unsafe {
        let array = Array<UInt8>(4, repeat: 0)
        let cp = acquireArrayRawData(array)

        // array 数组实际可访问的范围是 [0, 4)，而下述写操作访问了第 6 个字节，导致仓颉堆内存向前溢出 2 个字节。错误报告中使用 array[size+1] 表示该向后越界行为。
        cp.pointer.write(5, 2)
        releaseArrayRawData(cp)
    }
    ```

    对应的错误报告如下：

    ```text
    2025-05-22 10:53:09.564580 37872 F Gwp-Asan sanity check failed on raw array addr 0x7f6278a368
    2025-05-22 10:53:09.564761 37872 F Tail canary (array[size+1]) mismatch: expect: 0x4, actual: 0x2
    2025-05-22 10:53:09.564788 37872 F Gwp-Asan Aborted.
    ```

**仓颉 GC（Garbage Collection）异常**

使用 acquireArrayRawData 获取了数组的指针，但是未配套使用 releaseArrayRawData 释放数组的引用，可能造成仓颉 GC（Garbage Collection）异常。

在 runtime 退出时会检测被采样的数组是否调用了 releaseArrayRawData 释放。未释放时，会报告所有未释放的数组对应的堆地址。例如：

<!-- compile -->

```cangjie
unsafe {
    let array = Array<UInt8>(4, repeat: 0)
    let cp = acquireArrayRawData(array)
    cp.pointer.read()

    // 未使用 releaseArrayRawData
    return
}
```

对应的错误报告如下：

```text
2025-05-22 10:53:09.564761 1248614 F Unreleased array: 0x7fffd77f92d8
2025-05-22 10:53:09.564788 1248614 F Detect un-released array
```
