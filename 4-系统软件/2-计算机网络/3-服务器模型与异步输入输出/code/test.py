"""验证 4.2.3 服务器模型与异步输入输出配套代码与正文一致性 python3 test.py"""
import asyncio
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import server_async_io as sai

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. C100K 并发长连接内存核算与有界线程池过载准入保护
tpc_mb, ev_mb = sai.compare_concurrency_memory_mb(
    total_conns=100_000, pool_workers=256, user_stack_kb=2048, kernel_stack_kb=16, session_kb=4
)
pool = sai.BoundedTaskPool(max_workers=2, max_queue=2)
states = [pool.submit(i) for i in range(5)]
report(
    "c100k_memory_wall_and_bounded_pool",
    tpc_mb > 200_000.0
    and ev_mb < 1000.0
    and states == ["running", "running", "queued", "queued", "rejected"],
    f"tpc={tpc_mb}MiB event={ev_mb}MiB states={states}",
)

# 2. O(N) poll 线性扫描对比 O(K) epoll 就绪链表复杂度（N=10000 空闲连接中仅 K=3 活跃）
cluster = sai.EpollVsPollCluster()
for fd in range(10_000):
    cluster.open_socket(fd)
    cluster.epoll_ctl_add(fd, mode="LT")
for active_fd in (7, 512, 9999):
    cluster.on_nic_arrival(active_fd, b"ping")
poll_ready, poll_scanned = cluster.poll_wait()
epoll_ready, epoll_scanned = cluster.epoll_wait()
report(
    "poll_on_vs_epoll_ok_scaling",
    poll_ready == [7, 512, 9999]
    and epoll_ready == [7, 512, 9999]
    and poll_scanned == 10_000
    and epoll_scanned == 3,
    f"poll_scanned={poll_scanned} epoll_scanned={epoll_scanned}",
)

# 3. 水平触发（LT）与边缘触发（ET）部分读取饥饿复现及循环读取直至 EAGAIN 验证
lt_et = sai.EpollVsPollCluster()
lt_et.open_socket(1)
lt_et.open_socket(2)
lt_et.epoll_ctl_add(1, mode="LT")
lt_et.epoll_ctl_add(2, mode="ET")
lt_et.on_nic_arrival(1, b"A" * 8192)
lt_et.on_nic_arrival(2, b"B" * 8192)
ev_round1, _ = lt_et.epoll_wait()
# 第一轮两个描述符均只单次读取 4096 字节（残留 4096 字节未读完）
part_lt = lt_et.nonblocking_recv(1, 4096)
part_et = lt_et.nonblocking_recv(2, 4096)
# 无新包到达时再次 epoll_wait，LT 继续通知 fd=1，ET 不再通知 fd=2（残留 4096 字节饥饿滞留）
ev_round2, _ = lt_et.epoll_wait()
# 新包触发 fd=2 后采用 drain_et_until_eagain 循环抽干全部积压字节
lt_et.on_nic_arrival(2, b"C" * 1024)
ev_round3, _ = lt_et.epoll_wait()
drained_et = sai.drain_et_until_eagain(lt_et, 2, chunk_size=2048)
drained_lt = sai.drain_et_until_eagain(lt_et, 1, chunk_size=2048)
ev_round4, _ = lt_et.epoll_wait()
report(
    "lt_vs_et_partial_read_and_drain_eagain",
    sorted(ev_round1) == [1, 2]
    and ev_round2 == [1]
    and sorted(ev_round3) == [1, 2]
    and len(drained_et) == 4096 + 1024
    and len(drained_lt) == 4096
    and ev_round4 == [],
    f"r1={ev_round1} r2_only_lt={ev_round2} r3={ev_round3} r4={ev_round4}",
)

# 4. Linux io_uring 共享双环批量零/单次系统调用与预注册固定缓冲区（对比 Reactor 2*B 次切换）
storage = {"sock:10": b"GET / HTTP/1.1\r\n", "file:/data/a.bin": b"0123456789ABCDEF"}
ring = sai.IoUringSimulator(ring_entries=16, sqpoll=False)
ring.register_buffers({0: bytearray(64)})  # 1 次预注册系统调用
syscalls_before_batch = ring.syscalls
for idx in range(8):
    target = "sock:10" if idx % 2 == 0 else "file:/data/a.bin"
    ring.prep_sqe("READ_FIXED", target, 16, user_data=100 + idx, buf_id=0)
syscalls_after_prep = ring.syscalls  # 纯用户态写 SQ，0 次新增系统调用
cqes = ring.submit_and_reap(storage)  # 8 笔混合网络/文件 I/O 仅需 1 次 io_uring_enter
ring_sqpoll = sai.IoUringSimulator(ring_entries=16, sqpoll=True)
ring_sqpoll.prep_sqe("READ", "file:/data/a.bin", 16, user_data=1)
cqes_sqpoll = ring_sqpoll.submit_and_reap(storage)
report(
    "io_uring_batch_sq_cq_and_fixed_buffers",
    syscalls_after_prep == syscalls_before_batch
    and (ring.syscalls - syscalls_before_batch) == 1
    and len(cqes) == 8
    and all(n == 16 and fixed for _, n, fixed in cqes)
    and ring_sqpoll.syscalls == 0
    and len(cqes_sqpoll) == 1,
    f"batch8_syscalls={ring.syscalls - syscalls_before_batch} sqpoll_syscalls={ring_sqpoll.syscalls}",
)

# 5. 慢消费者应用层有界写缓冲高低水位线（High/Low Watermark）迟滞背压控制
wb = sai.WatermarkWriteBuffer(high_water=64 * 1024, low_water=16 * 1024)
ok1 = wb.enqueue(40 * 1024)  # 40 KiB < 64 KiB，继续允许生产
ok2 = wb.enqueue(30 * 1024)  # 70 KiB >= 64 KiB，触发高水位暂停（返回 False）
ok3 = wb.on_writable_flush(40 * 1024)  # 剩余 30 KiB > 16 KiB 低水位，保持暂停防抖动
ok4 = wb.on_writable_flush(16 * 1024)  # 剩余 14 KiB <= 16 KiB 低水位，恢复上游生产
report(
    "watermark_backpressure_hysteresis",
    (ok1, ok2, ok3, ok4) == (True, False, False, True),
    f"transitions={(ok1, ok2, ok3, ok4)} final_buf={wb.buffered}",
)

# 6. 真实操作系统回环非阻塞 asyncio 服务器，慢客户端隔离与并发快请求低延迟验证
all_match, max_fast_sec = asyncio.run(sai.run_asyncio_slow_client_isolation())
report(
    "real_asyncio_loopback_slow_client_isolation",
    all_match and max_fast_sec < 0.035,
    f"all_match={all_match} max_fast_sec={max_fast_sec}s (slow client slept 0.04s)",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
