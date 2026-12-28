# 服务器模型与异步输入输出

## 本节逻辑脉络与核心问题

<!-- 大纲 并发服务器 -->

![](fig/roadmap.svg){width=73%}

单机需在有限内存与核数下承载十万至百万并发长连接。本节依次剖析线程并发连接墙、`epoll` 多路复用、`io_uring` 共享双环与协程背压治理。

## 从单连接阻塞、有界线程池到 C10K 连接墙

![](fig/c10k_thread_wall.svg){width=72%}

单线程阻塞读写易被单个慢客户端卡死；有界线程池可防内存耗尽但受限于池容量 $M$，十万线程会撞上双栈内存、切换、缓存污染与锁争用四重墙。

## 十万长连接内存核算与有界队列准入实现

::: {.并排 left=52%}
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
:::

十万连接按每线程独立双栈需耗费约两百吉字节内存，剥离线程栈改为堆上轻量会话状态加有界工作池可将内存降至一吉字节以内。

## epoll 就绪多路复用、LT/ET 与主从多 Reactor

<!-- 大纲 事件驱动与输入输出多路复用 -->

![](fig/epoll_lt_et_reactor.svg){width=71%}

`poll` 每次全量拷贝并按 $O(N)$ 扫描；`epoll` 凭红黑树持久维护监控集与网卡中断回调就绪链表降至 $O(K)$，配合主从多反应堆释放多核并行性能。

## epoll 中断就绪收获与 ET 循环读取实现

::: {.并排 left=52%}
```python
    def epoll_wait(self):
        """仅收获当前就绪链表中的 K 个活跃项；LT 模式若缓冲未空则留待下轮通知。"""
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
:::

水平触发在缓冲区未空时持续通知；边缘触发仅在状态跳变时通知一次，必须配合非阻塞套接字循环读取直至捕获 `EAGAIN` 错误码。

## 从 Reactor 就绪通知到 io_uring 共享双环

![](fig/reactor_vs_io_uring.svg){width=72%}

Reactor 每笔读写需两次系统调用且普通磁盘文件缺页易同步阻塞；`io_uring` 凭共享内存提交环与完成环批量异步完成网络与文件请求。

## io_uring 共享提交环与完成环批量收割实现

::: {.并排 left=47%}
```python
    def prep_sqe(self, op, target, nbytes, user_data, buf_id=None):
        """仅在用户态共享提交环尾部写入请求描述符（零系统调用）。"""
        if len(self.sq) >= self.ring_entries:
            return False
        self.sq.append((op, target, nbytes, user_data, buf_id))
        return True
```

```python
    def submit_and_reap(self, storage):
        """单次系统调用（SQPOLL 模式为零次）批量提交并从完成环收获全部结果。"""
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
        return done
```
:::

用户态攒批写入提交队列项全程零系统调用，配合单次批量提交与预注册固定缓冲区，大幅削减特权级切换与页表锁定开销。

## 有栈与无栈协程对比及事件循环背压治理

<!-- 大纲 异步编程模型 -->

![](fig/coroutine_async_backpressure.svg){width=72%}

有栈协程凭动态微栈支持任意调用深度挂起，无栈协程编译为紧凑状态机达成零栈切换；事件循环严禁同步阻塞并须配写缓冲背压。

## 高低水位线迟滞背压与无栈协程回显实现

::: {.并排 left=51%}
```python
    def enqueue(self, nbytes):
        """写入待发字节；一旦达到高水位线即置位 paused 通知上游暂停生产。"""
        self.buffered += nbytes
        if self.buffered >= self.high_water:
            self.paused = True
        return not self.paused

    def on_writable_flush(self, sent_bytes):
        """内核可写事件排空部分数据；仅当回落至低水位线及以下才恢复上游生产。"""
        self.buffered = max(0, self.buffered - sent_bytes)
        if self.paused and self.buffered <= self.low_water:
            self.paused = False
        return not self.paused
```

```python
async def _echo_handler(reader, writer):
    """基于无栈协程 async/await 的非阻塞长度前缀回显处理函数，含 drain 背压。"""
    try:
        while True:
            hdr = await reader.readexactly(4)
            length = int.from_bytes(hdr, "big")
            payload = await reader.readexactly(length)
            writer.write(hdr + payload)
            await writer.drain()
    except asyncio.IncompleteReadError:
        pass
    finally:
        writer.close()
        await writer.wait_closed()
```
:::

写入积压触及高水位线时挂起上游生产协程（如 `await writer.drain()`），待排空至低水位线以下再唤醒，阻断慢客户端引发的内存耗尽。
