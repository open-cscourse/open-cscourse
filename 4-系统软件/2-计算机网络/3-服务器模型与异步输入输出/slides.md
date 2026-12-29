# 服务器模型与异步输入输出

## 十万长连接内存调度悬崖与事件驱动转型
<!-- 大纲 阻塞线程边界与有界池 -->

![](fig/thread_vs_event_loop.svg){width=64%}

单连接阻塞读写易被任意慢客户端冻结全局接收，每连接一线程在十万长连接下仅双栈空间便耗去约 197 GiB 内存并伴随高频切换与缓存污染。将连接状态剥离为堆上 4 KiB 会话帧并由事件循环统一调度，可把十万在线连接内存压缩至 1 GiB 以内。

## 并发内存账本与有界工作池准入控制

::: {.并排 left=55%}
```python
def compare_concurrency_memory_mb(
    total_conns,
    pool_workers=256,
    user_stack_kb=2048,
    kernel_stack_kb=16,
    session_kb=4,
):
    """对比每连接一线程与事件驱动加固定线程池在给定连接数下的内存占用（MiB）。"""
    per_thread_kb = user_stack_kb + kernel_stack_kb
    tpc_mb = (total_conns * per_thread_kb) / 1024.0
    event_mb = (total_conns * session_kb + pool_workers * per_thread_kb) / 1024.0
    return round(tpc_mb, 2), round(event_mb, 2)
```

```python
    def submit(self, conn_id):
        """若有空闲工作线程则直接占用，否则入有界队列；超限返回 False。"""
        if self.active < self.max_workers:
            self.active += 1
            return "running"
        if len(self.queue) < self.max_queue:
            self.queue.append(conn_id)
            return "queued"
        return "rejected"
```

预分配固定线程池配合上限为 $Q$ 的有界队列，能在突发流量超限时当场拒绝请求以守护进程内存上界。事件驱动架构仅将重计算移交有界工作池，彻底消除了空闲网络等待对内核线程栈的长期占用。
:::

## 无状态全集轮询与 epoll 红黑树就绪回调
<!-- 大纲 多路复用与异步双环 -->

![](fig/poll_vs_epoll_rbtree.svg){width=64%}

`select` 与 `poll` 在内核无持久状态，每轮调用都需全量拷入 $N$ 个描述符并在内核态与用户态各做一次 $O(N)$ 线性遍历。Linux `epoll` 用内核红黑树持久维护监控集，借网卡软中断执行 `ep_poll_callback` 按 $O(1)$ 推入就绪链表，使 `epoll_wait` 收敛至 $O(K)$。

## 水平触发与边缘触发的循环抽干边界

![](fig/epoll_lt_vs_et_drain.svg){width=64%}

接收缓冲到达 8 KiB 而单次仅读 4 KiB 时，水平触发会在后续轮次重复通知以确保残留字节被继续读取。边缘触发（`EPOLLET`）仅在状态跳变瞬间通知一次，必须绑定 `O_NONBLOCK` 非阻塞套接字并循环调用 `recv` 直至捕获 `EAGAIN`。

## epoll 就绪链表收获与边缘触发抽干实现

::: {.并排 left=55%}
```python
        batch_len = len(self.ready_queue)
        events = []
        for _ in range(batch_len):
            fd = self.ready_queue.popleft()
            self.in_ready.remove(fd)
            if self.sockets[fd]:
                events.append(fd)
                if self.epoll_modes.get(fd) == "LT":
                    self.ready_queue.append(fd)
                    self.in_ready.add(fd)
        return events, batch_len
```

```python
def drain_et_until_eagain(cluster, fd, chunk_size=4096):
    """边缘触发（ET）下循环非阻塞读取直至捕获 EAGAIN，防止残留数据饥饿。"""
    chunks = []
    while True:
        try:
            data = cluster.nonblocking_recv(fd, chunk_size)
        except BlockingIOError:
            break
        if not data:
            break
        chunks.append(data)
    return b"".join(chunks)
```

非阻塞套接字返回 0 字节代表远端已发送挥手报文正常关闭连接，而抛出 `EAGAIN` 代表连接存活且当前缓冲区已读空。每次边缘触发唤醒后持续读取至 `EAGAIN`，才能彻底杜绝半包残留引发的连接假死饥饿。
:::

## 主从多 Reactor 分工与 SO_REUSEPORT 无锁分流

![](fig/multi_reactor_reuseport.svg){width=64%}

主从多 Reactor 由主线程负责建连分发，每核绑定独立从 Reactor 在核本地串行完成连接全生命周期的非阻塞收发与协议拆帧。针对超高频短连接握手场景，Linux `SO_REUSEPORT` 通过内核四元组一致性哈希将报文直接分流至多条独立监听队列。

## 从就绪双系统调用到 io_uring 共享双环异步完成

![](fig/io_uring_dual_rings.svg){width=64%}

Reactor 就绪模式每笔收发需两次特权级切换，且 `epoll` 注册普通磁盘文件直接报错 `EPERM`，缺页读盘会同步冻结事件循环。Linux `io_uring` 通过 `mmap` 在用户态与内核态共享提交环与完成环，统一了网络套接字与普通磁盘文件的异步完成流水线。

## io_uring 零调用攒批填充与批量收割实现

::: {.并排 left=55%}
```python
        if self.sq and not self.sqpoll:
            self.syscalls += 1
        while self.sq:
            op, target, nbytes, udata, buf_id = self.sq.popleft()
            raw = storage.get(target, b"")[:nbytes]
            used_fixed = buf_id in self.fixed_buffers
            if used_fixed:
                self.fixed_buffers[buf_id][: len(raw)] = raw
            self.cq.append((udata, len(raw), used_fixed))
        done = list(self.cq)
        self.cq.clear()
```

```python
    def prep_sqe(self, op, target, nbytes, user_data, buf_id=None):
        """仅在用户态共享提交环尾部写入请求描述符（零系统调用）。"""
        if len(self.sq) >= self.ring_entries:
            return False
        self.sq.append((op, target, nbytes, user_data, buf_id))
        return True
```

应用在用户态填写多条提交队列项全程不触发系统调用，攒批后凭单次 `io_uring_enter` 或 `IORING_SETUP_SQPOLL` 内核轮询即可批量推进。配合预注册固定缓冲区免去逐包页表锁定，高频小包场景下的内核开销被显著摊薄。
:::

## 回调地狱演进至有栈与无栈协程状态机
<!-- 大纲 协程状态机与背压闭环 -->

![](fig/callback_to_coroutine_fsm.svg){width=64%}

手写嵌套回调将连续业务流程切碎为堆上闭包并打断异常传播链，用户态协程配合事件循环恢复了直观的同步顺序写法。有栈协程凭 2 KiB 动态微栈支持任意调用深度直接挂起，无栈协程在编译期生成紧凑有限状态机帧从而达成零独立栈预留与零栈切换。

## 事件循环非阻塞铁律与慢消费者迟滞背压

![](fig/event_loop_backpressure.svg){width=64%}

单线程事件循环串联托管上万个协作式协程，任何遗留同步阻塞调用或毫秒级重计算都必须经 `run_in_executor` 卸载至后台池。面对零窗口慢客户端，应用层有界写缓冲须设定高低水位线迟滞区间，在超限处反向挂起上游生产协程以防内存耗尽。

## 高低水位迟滞写缓冲与无栈协程回显实现

::: {.并排 left=55%}
```python
    try:
        while True:
            hdr = await reader.readexactly(4)
            length = int.from_bytes(hdr, "big")
            payload = await reader.readexactly(length)
            writer.write(hdr + payload)
            await writer.drain()
    except asyncio.IncompleteReadError:
        pass
```

```python
    def on_writable_flush(self, sent_bytes):
        """内核可写事件排空部分数据；仅当回落至低水位线及以下才恢复上游生产。"""
        self.buffered = max(0, self.buffered - sent_bytes)
        if self.paused and self.buffered <= self.low_water:
            self.paused = False
        return not self.paused
```

待发积压触及高水位线时 `await writer.drain()` 挂起当前协程，直至可写事件将缓冲区排空回落到低水位线以下才恢复生产。双阈值迟滞控制既阻断了慢客户端导致的用户态待发队列无界膨胀，又消除了单一阈值附近的高频挂起唤醒抖动。
:::
