"""4.2.3 服务器模型与异步输入输出配套教学模型与真实异步套接字验证代码。"""
import asyncio
from collections import deque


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


class BoundedTaskPool:
    """配合有界等待队列的预分配线程池准入模型，队列满时立即拒绝防内存耗尽。"""

    def __init__(self, max_workers, max_queue):
        self.max_workers = max_workers
        self.max_queue = max_queue
        self.active = 0
        self.queue = deque()

    def submit(self, conn_id):
        """若有空闲工作线程则直接占用，否则入有界队列；超限返回 False。"""
        if self.active < self.max_workers:
            self.active += 1
            return "running"
        if len(self.queue) < self.max_queue:
            self.queue.append(conn_id)
            return "queued"
        return "rejected"


class EpollVsPollCluster:
    """对比 O(N) poll 线性扫描与 O(K) epoll 就绪回调及 LT/ET 触发语义。"""

    def __init__(self):
        self.sockets = {}
        self.poll_set = set()
        self.epoll_modes = {}
        self.ready_queue = deque()
        self.in_ready = set()

    def open_socket(self, fd):
        self.sockets[fd] = bytearray()
        self.poll_set.add(fd)

    def epoll_ctl_add(self, fd, mode="LT"):
        """向内核持久监控集注册描述符（LT 或 ET），若已有数据则入就绪链表。"""
        self.epoll_modes[fd] = mode
        if self.sockets[fd] and fd not in self.in_ready:
            self.ready_queue.append(fd)
            self.in_ready.add(fd)

    def poll_wait(self):
        """线性扫描全部 N 个监控描述符，返回 (就绪列表, 扫描次数 N)。"""
        ready = []
        scanned = 0
        for fd in sorted(self.poll_set):
            scanned += 1
            if self.sockets[fd]:
                ready.append(fd)
        return ready, scanned

    def on_nic_arrival(self, fd, payload):
        """模拟网卡中断回调写入套接字接收缓冲，并按 O(1) 推入 epoll 就绪链表。"""
        self.sockets[fd].extend(payload)
        if fd in self.epoll_modes and fd not in self.in_ready:
            self.ready_queue.append(fd)
            self.in_ready.add(fd)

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

    def nonblocking_recv(self, fd, max_bytes):
        """模拟 O_NONBLOCK 非阻塞读取，缓冲区为空时抛出 BlockingIOError(EAGAIN)。"""
        buf = self.sockets[fd]
        if not buf:
            raise BlockingIOError("EAGAIN")
        chunk = bytes(buf[:max_bytes])
        del buf[:max_bytes]
        return chunk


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


class IoUringSimulator:
    """模拟 Linux io_uring 用户态与内核态共享提交环（SQ）和完成环（CQ）。"""

    def __init__(self, ring_entries=64, sqpoll=False):
        self.ring_entries = ring_entries
        self.sqpoll = sqpoll
        self.sq = deque()
        self.cq = deque()
        self.fixed_buffers = {}
        self.syscalls = 0

    def register_buffers(self, buf_map):
        """预注册固定内存缓冲区，避免每次异步 I/O 重复执行页表锁定与解除。"""
        self.fixed_buffers.update(buf_map)
        self.syscalls += 1

    def prep_sqe(self, op, target, nbytes, user_data, buf_id=None):
        """仅在用户态共享提交环尾部写入请求描述符（零系统调用）。"""
        if len(self.sq) >= self.ring_entries:
            return False
        self.sq.append((op, target, nbytes, user_data, buf_id))
        return True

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


class WatermarkWriteBuffer:
    """带高低水位线迟滞控制的应用层有界写缓冲，向慢消费者施加反向背压。"""

    def __init__(self, high_water, low_water):
        self.high_water = high_water
        self.low_water = low_water
        self.buffered = 0
        self.paused = False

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


async def run_asyncio_slow_client_isolation():
    """启动真实回环异步服务器，验证单线程事件循环中慢客户端不会阻塞并发快请求。"""
    server = await asyncio.start_server(_echo_handler, "127.0.0.1", 0)
    host, port = server.sockets[0].getsockname()[:2]
    loop = asyncio.get_running_loop()

    async def slow_client():
        r, w = await asyncio.open_connection(host, port)
        msg = b"slow-client-frame"
        w.write(len(msg).to_bytes(4, "big") + msg[:5])
        await w.drain()
        await asyncio.sleep(0.04)
        w.write(msg[5:])
        await w.drain()
        echoed = await r.readexactly(4 + len(msg))
        w.close()
        await w.wait_closed()
        return echoed[4:]

    async def fast_client(idx):
        t0 = loop.time()
        r, w = await asyncio.open_connection(host, port)
        msg = f"fast-{idx}".encode("utf-8")
        w.write(len(msg).to_bytes(4, "big") + msg)
        await w.drain()
        echoed = await r.readexactly(4 + len(msg))
        w.close()
        await w.wait_closed()
        return echoed[4:], loop.time() - t0

    async with server:
        slow_task = asyncio.create_task(slow_client())
        await asyncio.sleep(0.005)
        fast_results = await asyncio.gather(*(fast_client(i) for i in range(6)))
        slow_reply = await slow_task
    max_fast_sec = max(dt for _, dt in fast_results)
    all_match = slow_reply == b"slow-client-frame" and all(
        rep == f"fast-{i}".encode("utf-8") for i, (rep, _) in enumerate(fast_results)
    )
    return all_match, round(max_fast_sec, 4)
