"""验证 3.6.2 RTL 设计与仿真调试配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import rtl_sim_debug as rsd

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 分层事件队列阻塞赋值调度竞态 vs 非阻塞赋值 NBA 区确定性移位验证
blk_fwd, nb_fwd = rsd.simulate_event_queue_race((10, 20, 30), d_in=99, reverse_order=False)
blk_rev, nb_rev = rsd.simulate_event_queue_race((10, 20, 30), d_in=99, reverse_order=True)
report(
    "stratified_event_queue_nba_determinism",
    blk_fwd == (99, 99, 99)
    and blk_rev == (99, 10, 20)
    and nb_fwd == (99, 10, 20)
    and nb_rev == (99, 10, 20),
    f"blk_fwd={blk_fwd} blk_rev={blk_rev} nb_fwd={nb_fwd} nb_rev={nb_rev}",
)

# 2. 扩展最高位（MSB）参数化同步 FIFO 满空判定、回绕与同时读写零丢包验证
fifo = rsd.SyncFifo(addr_bits=2)
for val in (11, 22, 33, 44):
    p_rdy, _, _ = fifo.step(push_valid=True, push_data=val, pop_ready=False)
full_flag = fifo.is_full() and not fifo.is_empty()
# 满状态下尝试只写被反压拒绝；同拍弹出队首 11 后再压入 55
p_rdy_full, pop_v0, pop_d0 = fifo.step(push_valid=True, push_data=999, pop_ready=True)
p_rdy_next, _, _ = fifo.step(push_valid=True, push_data=55, pop_ready=False)
drained = []
for _ in range(4):
    _, pv, pd = fifo.step(push_valid=False, push_data=None, pop_ready=True)
    if pv:
        drained.append(pd)
report(
    "sync_fifo_msb_wrap_full_empty",
    full_flag
    and not p_rdy_full
    and (pop_v0, pop_d0) == (True, 11)
    and p_rdy_next
    and drained == [22, 33, 44, 55]
    and fifo.is_empty(),
    f"full={full_flag} first_pop={pop_d0} drained={drained}",
)

# 3. 跨时钟域（CDC）4 位二进制指针采样撕裂隐患 vs 格雷码单比特跳变零伪值验证
cdc_stats = rsd.analyze_cdc_pointer_crossing(bits=4)
report(
    "cdc_gray_code_vs_binary_tearing",
    cdc_stats["binary"] == (4, 8, 48) and cdc_stats["gray"] == (1, 0, 0),
    f"binary={cdc_stats['binary']} gray={cdc_stats['gray']}",
)

# 4. 四值逻辑 RTL X 态乐观性（if(X) 静默走假分支）vs 零延时门级网表 X 传播验证
x_diff = rsd.eval_x_optimism_rtl_vs_gate(sel="X", a="1", b="0")
x_same = rsd.eval_x_optimism_rtl_vs_gate(sel="X", a="1", b="1")
det_1 = rsd.eval_x_optimism_rtl_vs_gate(sel="1", a="1", b="0")
report(
    "four_state_x_optimism_vs_gate_mux",
    x_diff == ("0", "X", "X") and x_same == ("1", "X", "1") and det_1 == ("1", "1", "1"),
    f"selX_diff={x_diff} selX_same={x_same} det1={det_1}",
)

# 5. 结构化 CDC 静态规则检查器拦截缺同步器、组合毛刺源与多比特二进制直连验证
sample_paths = [
    ("local_pipe", "clk_a", "clk_a", 32, False, False, "binary"),
    ("irq_raw", "clk_a", "clk_b", 1, False, True, "level"),
    ("en_comb_cdc", "clk_a", "clk_b", 1, True, False, "level"),
    ("wptr_bin_cdc", "clk_w", "clk_r", 5, True, True, "binary"),
    ("wptr_gray_ok", "clk_w", "clk_r", 5, True, True, "gray"),
    ("ctrl_2ff_ok", "clk_a", "clk_b", 1, True, True, "level"),
]
viols = rsd.static_cdc_lint_check(sample_paths)
report(
    "structural_cdc_static_lint",
    viols
    == [
        ("irq_raw", "MISSING_SYNC"),
        ("en_comb_cdc", "COMB_GLITCH_BEFORE_SYNC"),
        ("wptr_bin_cdc", "MULTIBIT_BINARY_TEARING"),
    ],
    f"violations={viols}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
