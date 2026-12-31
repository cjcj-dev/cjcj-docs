# 网络编程概述

网络通信是两个设备通过计算机网络进行数据交换的过程。通过编写软件达成网络通信的行为即为网络编程。

仓颉为开发者提供分层的网络编程能力：标准库 `std.net` 提供传输层套接字抽象，扩展库 `stdx.net.http` 与 `stdx.net.tls` 提供应用层 HTTP、WebSocket 与 TLS 协议支持。

- **传输层（`std.net`）**：分为不可靠数据报传输与可靠字节流传输两类，分别抽象为 `DatagramSocket`（如 `UdpSocket`）和 `StreamSocket`（如 `TcpSocket`），同时支持面向连接与无连接的 Unix Domain Socket（`UnixSocket` / `UnixDatagramSocket`）。
- **应用层（`stdx.net.http` / `stdx.net.tls`）**：支持 HTTP/1.0、HTTP/1.1、HTTP/2.0、TLS 1.2/1.3（含 TLS 1.3 session ticket）以及从 HTTP 协议升级至 WebSocket 协议的双向全双工通信。

---

## M:N 轻线程阻塞语义与原生异步 I/O 后端

仓颉网络 API 在编程模型上保持直观的同步阻塞风格，但在底层由全平台统一的 **M:N 轻线程调度器**（`cjcj-runtime`）与操作系统原生异步 I/O 设施驱动：当某条仓颉轻线程等待套接字可读/可写或超时时，调度器会将其挂起并把底层 OS 工作线程让渡给其他就绪轻线程，不会阻塞系统线程。

自 `v0.0.9` 起，全部原生平台均接入纯仓颉自举运行时（`rt_net` + `rt_sched`）的原生异步网络栈与零拷贝直接套接字读写：

| 平台 | 默认异步 I/O 后端 | 可选 / 专项特性 |
|---|---|---|
| **Linux（含 Android / OHOS）** | 共享边缘触发 **`epoll`** | 零拷贝直接 Socket 读写与 TCP 向量写（`writev`）。标准 Linux 可选 `io_uring`，见下文。 |
| **macOS / iOS** | 原生 **`kqueue`** | 零拷贝直接 Socket 读写 + TCP 向量写（`writev`） |
| **Windows** | 重叠 Winsock **IOCP** | 原生重叠 I/O 完成端口 + 零拷贝直接 Socket 读写 |
| **WebAssembly** | `wasi:sockets@0.2` / `0.3`（`wasm32-wasip2` / `wasm32-wasip3`） | 基于 Component Model 与异步 `waitable-set`（详见 [WebAssembly (Wasm32) 开发指南](../compile_and_build/wasm32.md)） |

---

## Linux 上的 Per-P `io_uring`

在 Linux 上，可用 [`CJCJ_IO_URING=1`](../Appendix/runtime_env.md#cjcj_io_uring) 启用 `io_uring`。默认后端仍为 `epoll`。Android 和 OHOS 不使用此开关。

`v0.0.10` 的 `rt_net` 支持按调度器的逻辑处理器（P）分片。每个分片维护独立的提交队列和完成队列，通过 `SO_REUSEPORT` 让多个监听套接字在同一端口接收连接。

- **任务处理**：优先使用 `SINGLE_ISSUER|DEFER_TASKRUN`，由提交线程集中处理完成事件。内核不支持时，依次尝试 `COOP_TASKRUN` 和基础模式。若无法创建环，则回退到 `epoll`。
- **固定缓冲区**：内核支持时，可为环注册一组固定缓冲区（fixed buffers），按索引提交读写请求。缓冲区仍在使用时不能注销。

## HTTP/1.1 长连接复用（`v0.0.10`）

`stdx.net.http` 为每条连接保留一个 `RequestScratch`，复用控制头解析所需的临时空间。请求字段保存在独立快照中，后续请求不会覆盖已交给应用的字段。响应端复用预编码的状态行和连接头，直接写出自动生成的 `Content-Length`。

零分配指请求头解析时的临时空间复用。应用代码和按需构造的 `HttpHeaders` 仍可能分配内存。HTTP/1.1 Keep-Alive 基准的吞吐量提高了 **47.2%**。

对于 `/search?q=cjcj&page=2` 这类请求目标，`URL.parse` 在一次扫描中解析路径与查询串，基准加速 **1.71×**。包含片段标记或反斜杠时仍使用完整解析流程。

---

## HTTP/1.1、TLS 与真实框架性能（`v0.0.9`）

`v0.0.9` 对 `stdx.net.http` 与 `stdx.net.tls` 的服务端与客户端热路径进行了系统性优化：

- **HTTP/1.1 零拷贝热路径**：采用 256 字节查表（LUT）与 64 位 `headerMask` 的单趟字节切片头解析、按秒缓存的 37 字节 RFC 9110 `Date` 响应头、零分配双层时间轮（`TimerWheel`）、常用头快速索引、延迟构造头部 Map、零装箱协议枚举、小响应合并写出以及原生 TCP 缓冲池化，同时移除服务端 20k 连接数硬上限。
- **TLS 优化**：缓存 `SSL_CTX`、采用堆外 BIO 缓冲并启用 TLS 1.3 session ticket，强化 X.509 关键扩展 fail-closed 校检。

### 实测 HTTP/1.1 性能参考

测试环境：AMD Ryzen 9 9950X3D（16C / 32 逻辑核），Linux WSL2 回环，静默主机，`RLIMIT_NOFILE=65535`。所有仓颉服务端使用**默认 256 MiB 堆**（无重复请求缓存、无硬编码请求头模板），与 Go 1.26.3 `net/http` 交错压测 3 轮取中位数（预热 1.5s、采样 4.0s），所有轮次错误数为 `0`：

| 场景 | 并发配置 | `cjcj v0.0.9` 中位 RPS（峰值） | 对比基线 | p99 延迟对比 | RSS (MB) |
|---|---|---:|---:|---:|---:|
| 裸 `GET /helloworld` | `c=128 × 8t` | 774,737 (948,714) | Go 1.26.3: 146,045 (`5.30×`) | 0.72 ms vs 7.71 ms | 141.6 |
| 裸 `GET /helloworld` | `c=512 × 8t` | 1,002,920 (1,005,921) | Go 1.26.3: 393,935 (`2.55×`) | 1.28 ms vs 12.25 ms | 185.6 |
| 裸 `GET /helloworld` | `c=512 × 12t` | 1,104,012 (1,131,843) | Go 1.26.3: 412,331 (`2.68×`) | 2.31 ms vs 13.78 ms | 201.9 |
| 动态变化请求（唯一 Query/Cookie/Auth/UA/动态头） | `c=128 × 8t` | 901,984 (904,146) | Go 1.26.3: 128,868 (`7.00×`) | 0.51 ms vs 9.19 ms | 149.6 |
| 动态变化请求（唯一 Query/Cookie/Auth/UA/动态头） | `c=512 × 8t` | 924,521 (934,852) | Go 1.26.3: 369,999 (`2.50×`) | 1.51 ms vs 13.63 ms | 196.3 |
| 零修改 `fountain/fdemo` | `c=128 × 8t` | 463,901 (464,897) | `v0.0.8` ~200k (`2.32×`) / 官方 SDK ~220k (`2.11×`) | 2.87 ms | 290.8 |
