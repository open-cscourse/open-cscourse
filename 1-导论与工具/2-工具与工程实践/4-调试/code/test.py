"""验证 1.2.4 调试配套代码功能与正文幻灯片逐字一致性，运行方式为 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import debug_sim as ds

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 执行轨迹二分定位状态首次污染点（1000 步轨迹仅需不超过 10 次观测锁定第 637 步）
trace = [{"step": k, "balance": 100 if k < 637 else -5} for k in range(1000)]
first_bad, probes = ds.bisect_first_infection(trace, lambda st: st["balance"] >= 0)
report(
    "bisect_first_infection",
    first_bad == 637 and probes <= 10,
    f"first_bad={first_bad} probes={probes}",
)

# 2. 差分输入最小化（从 32 条混合操作中自动裁剪出同时出现触发崩溃的 2 条关键项）
raw_ops = [f"NOP_{i}" for i in range(14)] + ["LOCK_A"] + [f"CALC_{i}" for i in range(15)] + ["FREE_A", "READ_A"]
min_ops = ds.delta_minimize_input(raw_ops, lambda seq: "FREE_A" in seq and "READ_A" in seq)
report(
    "delta_minimize_input",
    min_ops == ["FREE_A", "READ_A"],
    f"minimized={min_ops}",
)

# 3. AddressSanitizer 8:1 影子内存拦截非 8 字节对齐尾部越界与左侧红区下溢
asan = ds.MiniASanAllocator(total_bytes=512)
buf = asan.malloc(20)  # 2 个完整 8B 槽位 + 1 个仅前 4B 合法的尾槽
r_ok = asan.check_access(buf + 16, size=4)       # 访问字节 16..19，合法
r_tail = asan.check_access(buf + 18, size=4)     # 访问字节 18..21，字节 20 越过影子值 4
r_left = asan.check_access(buf - 1, size=1)      # 访问左红区
report(
    "asan_redzone_and_partial_tail",
    r_ok == ("ok", None)
    and r_tail == ("heap-buffer-overflow", buf + 20)
    and r_left == ("heap-buffer-overflow", buf - 1),
    f"ok={r_ok[0]} tail={r_tail} left={r_left}",
)

# 4. AddressSanitizer 释放隔离毒化拦截悬垂指针读写（Use-After-Free）
asan.free(buf)
r_uaf = asan.check_access(buf + 4, size=2)
buf2 = asan.malloc(16)
report(
    "asan_quarantine_use_after_free",
    r_uaf == ("heap-use-after-free", buf + 4) and buf2 != buf,
    f"uaf={r_uaf} new_addr_isolated={buf2 != buf}",
)

# 5. 软件断点指令覆写、PC 回退、单步重装闭环（循环体内连续 5 次命中且不破坏累加结果）
prog = [
    ("MOV", "acc", 0),           # 0
    ("MOV", "i", 1),             # 1
    ("ADD", "acc", "i"),         # 2 <- 循环体断点目标地址
    ("ADD", "i", 1),             # 3
    ("JMP_LT", "i", 6, 2),       # 4 (i = 1..5 共执行 5 轮，acc 应为 15)
    ("HALT",),                   # 5
]
vm = ds.TraceeVM(prog)
dbg = ds.MiniTrapDebugger(vm)
dbg.set_breakpoint(2)
hits = []
while True:
    ev, pc = dbg.continue_exec()
    if ev == "EXITED":
        break
    # 停在断点时，PC 必须已回退到 2，且内存可见原指令而非 TRAP
    hits.append((pc, vm.code[2][0], vm.regs["i"]))
report(
    "software_breakpoint_rearm_loop",
    len(hits) == 5
    and all(pc == 2 and op == "ADD" for pc, op, _ in hits)
    and vm.regs["acc"] == 15,
    f"hits={len(hits)} final_acc={vm.regs['acc']}",
)

# 6. 条件软件断点自动跳过前序迭代并精准停在异常条件轮次
vm_cond = ds.TraceeVM(prog)
dbg_cond = ds.MiniTrapDebugger(vm_cond)
dbg_cond.set_breakpoint(2, cond_fn=lambda m: m.regs["i"] == 4)
ev1, pc1 = dbg_cond.continue_exec()
stopped_i = vm_cond.regs["i"]
ev2, _ = dbg_cond.continue_exec()
report(
    "conditional_breakpoint",
    ev1 == "BREAKPOINT" and pc1 == 2 and stopped_i == 4 and ev2 == "EXITED" and vm_cond.regs["acc"] == 15,
    f"stopped_at_i={stopped_i} final_acc={vm_cond.regs['acc']}",
)

# 7. 跨节点分布式追踪克服物理时钟偏斜，按兰波特逻辑时钟定位最深层首发故障跨度
spans = [
    # 物理墙上时钟 wall_ms 在 worker-gpu 上快了 80 ms，若按物理时钟排会误判因果顺序
    {"trace_id": "T-9", "span_id": "S3", "parent_id": "S2", "service": "gpu-kernel", "lamport_ts": 12, "wall_ms": 950, "status": "ERROR"},
    {"trace_id": "T-9", "span_id": "S1", "parent_id": None, "service": "api-gw", "lamport_ts": 1, "wall_ms": 1000, "status": "ERROR"},
    {"trace_id": "T-2", "span_id": "X1", "parent_id": None, "service": "other-req", "lamport_ts": 2, "wall_ms": 990, "status": "ERROR"},
    {"trace_id": "T-9", "span_id": "S2", "parent_id": "S1", "service": "rpc-sched", "lamport_ts": 5, "wall_ms": 1004, "status": "ERROR"},
    {"trace_id": "T-9", "span_id": "S4", "parent_id": "S1", "service": "auth-cache", "lamport_ts": 3, "wall_ms": 1001, "status": "OK"},
]
ordered_ids, root_err = ds.locate_trace_root_cause(spans, "T-9")
report(
    "distributed_trace_lamport_root_cause",
    ordered_ids == ["S1", "S4", "S2", "S3"] and root_err is not None and root_err["span_id"] == "S3",
    f"causal_order={ordered_ids} root_cause={root_err['span_id'] if root_err else None}",
)

# 8. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
