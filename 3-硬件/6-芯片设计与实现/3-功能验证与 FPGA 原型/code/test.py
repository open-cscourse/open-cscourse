"""验证 3.6.3 功能验证与 FPGA 原型配套代码与正文一致性 python3 test.py"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import verif_fpga as vf

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 受约束随机验证（CRV）与 3x4=12 功能交叉覆盖率（Cross Coverage）收敛验证
# 无偏轻载随机（p_push=0.20, p_pop=0.55）跑 400 拍仍无法触达满态（仅命中 8/12 = 66.67% 交叉仓）
naive_crv = vf.run_fifo_crv_session(depth=4, phase_weights=[(400, 0.20, 0.55)], seed=2026)
# 覆盖率反馈驱动的多阶段加权随机（突发灌满 + 高压并发读写 + 排空）仅 240 拍即达 12/12 = 100.0%
guided_crv = vf.run_fifo_crv_session(
    depth=4,
    phase_weights=[(80, 0.80, 0.15), (80, 0.65, 0.65), (80, 0.15, 0.80)],
    seed=2026,
)
report(
    "crv_cross_coverage_closure",
    naive_crv["hit_count"] == 8
    and naive_crv["cross_cov"] == 0.6667
    and naive_crv["mismatches"] == 0
    and guided_crv["hit_count"] == 12
    and guided_crv["cross_cov"] == 1.0
    and guided_crv["mismatches"] == 0,
    f"naive={naive_crv['hit_count']}/{naive_crv['total_bins']}({naive_crv['cross_cov']:.2%}) "
    f"guided={guided_crv['hit_count']}/{guided_crv['total_bins']}({guided_crv['cross_cov']:.2%})",
)

# 2. 处理器提交级锁步差分测试（Commit-Level DiffTest）与异步外设中断/MMIO 对齐验证
prog = {
    0x000: ("ADDI", 1, 0, 10),      # x1 = 10
    0x004: ("MMIO_LD", 2, 0, 0),    # x2 = 外设计时器读回值 0x002A (42)
    0x100: ("ADDI", 3, 1, 5),       # 异步中断服务入口 0x100, x3 = x1 + 5 = 15
    0x104: ("ADD", 4, 2, 3),        # x4 = x2 + x3 = 42 + 15 = 57
}
rtl_trace_ok = [
    {"valid_commit": False},  # 取指/译码气泡拍
    {"valid_commit": True, "pc": 0x000, "rd": 1, "wdata": 10},
    {"valid_commit": False},  # 外设总线多拍等待拍
    {"valid_commit": True, "pc": 0x004, "rd": 2, "wdata": 42, "mmio_data": 42},
    {"valid_commit": True, "pc": 0x100, "rd": 3, "wdata": 15, "irq_taken": True},
    {"valid_commit": True, "pc": 0x104, "rd": 4, "wdata": 57},
]
# 模拟 RTL 旁路转发故障导致 x4 读到旧值 0+15=15 而非 57
rtl_trace_bug = [dict(e) for e in rtl_trace_ok]
rtl_trace_bug[-1] = {"valid_commit": True, "pc": 0x104, "rd": 4, "wdata": 15}

diff_synced = vf.run_commit_difftest(prog, rtl_trace_ok, sync_async_events=True)
diff_unsynced = vf.run_commit_difftest(prog, rtl_trace_ok, sync_async_events=False)
diff_catch_bug = vf.run_commit_difftest(prog, rtl_trace_bug, sync_async_events=True)
report(
    "commit_difftest_async_sync",
    diff_synced["pass"]
    and diff_synced["committed"] == 4
    and not diff_unsynced["pass"]
    and not diff_catch_bug["pass"]
    and diff_catch_bug["fail_cycle"] == 5
    and diff_catch_bug["ref_state"] == (0x104, 4, 57),
    f"synced={diff_synced['pass']} unsynced_pass={diff_unsynced['pass']} "
    f"bug_caught_at_cyc={diff_catch_bug['fail_cycle']}",
)

# 3. 有界模型检验（BMC）搜寻 8 拍指针回绕最短反例波形（对比 3000 拍常规随机仿真漏检）
rng = random.Random(7)
st = (0, 0, 0, 0)
rand_caught = False
for _ in range(3000):
    inp = (1 if rng.random() < 0.25 else 0,
           1 if rng.random() < 0.50 else 0,
           1 if rng.random() < 0.05 else 0)
    st = vf.step_ring_fifo_rtl(st, inp, buggy=True)
    if not vf.check_ring_fifo_sva(st):
        rand_caught = True
        break

alphabet = [(p, q, h) for p in (0, 1) for q in (0, 1) for h in (0, 1)]
bmc_buggy = vf.bmc_check_invariant(
    (0, 0, 0, 0), alphabet,
    lambda s, x: vf.step_ring_fifo_rtl(s, x, buggy=True),
    vf.check_ring_fifo_sva, max_bound=10,
)
bmc_fixed = vf.bmc_check_invariant(
    (0, 0, 0, 0), alphabet,
    lambda s, x: vf.step_ring_fifo_rtl(s, x, buggy=False),
    vf.check_ring_fifo_sva, max_bound=12,
)
report(
    "bmc_shortest_counterexample",
    (not rand_caught)
    and bmc_buggy["cex_cycle"] == 8
    and len(bmc_buggy["cex_trace"]) == 8
    and bmc_fixed["cex_cycle"] is None
    and bmc_fixed["proven_up_to"] == 12,
    f"rand3000_caught={rand_caught} bmc_cex_cycle={bmc_buggy['cex_cycle']} "
    f"explored={bmc_buggy['explored']} fixed_proven={bmc_fixed['proven_up_to']}",
)

# 4. FPGA 4-LUT 配置 SRAM 真值表映射与 6 变量组合锥分解逻辑等价性检查（LEC）
def cone6_rtl(a, b, c, d, e, f):
    sub = (a & b) ^ (c | d)
    return (sub & e) ^ ((~sub & 1) & f)


lut_stage1 = vf.build_klut_sram(4, lambda a, b, c, d: (a & b) ^ (c | d))
lut_stage2 = vf.build_klut_sram(4, lambda sub, e, f, _unused: (sub & e) ^ ((1 - sub) & f))

lec_mismatch = 0
for vec in range(1 << 6):
    bits = tuple((vec >> i) & 1 for i in range(6))
    a, b, c, d, e, f = bits
    sub_out = vf.eval_klut(lut_stage1, (a, b, c, d))
    fpga_out = vf.eval_klut(lut_stage2, (sub_out, e, f, 0))
    if fpga_out != cone6_rtl(a, b, c, d, e, f):
        lec_mismatch += 1

# 同时检验 1 位全加器进位输出 cout(a, b, cin) 的 4-LUT 16 位配置真值表十六进制值
fa_cout_sram = vf.build_klut_sram(4, lambda a, b, cin, _u: (a & b) | (a & cin) | (b & cin))
report(
    "klut_mapping_and_lec",
    lec_mismatch == 0 and lut_stage1 == 0x7778 and fa_cout_sram == 0xE8E8,
    f"lec_mismatch={lec_mismatch}/64 lut_stage1=0x{lut_stage1:04X} fa_cout=0x{fa_cout_sram:04X}",
)

# 5. 四级平台启动 Linux（2e9 周期）耗时对比与 FPGA vs ASIC 千万美元掩膜盈亏平衡点核算
plat = vf.evaluate_fpga_asic_tradeoff(
    workload_cycles=2.0e9,
    sw_sim_khz=5.0,
    emulator_mhz=2.0,
    fpga_proto_mhz=50.0,
    asic_ghz=2.0,
    nre_asic_usd=12_000_000,
    unit_asic_usd=35.0,
    unit_fpga_usd=435.0,
)
report(
    "prototyping_speedup_and_nre_crossover",
    plat["sw_sim_days"] == 4.63
    and plat["emulator_s"] == 1000.0
    and plat["fpga_proto_s"] == 40.0
    and plat["asic_s"] == 1.0
    and plat["proto_speedup_vs_sw"] == 10000.0
    and plat["crossover_units"] == 30000,
    f"sw={plat['sw_sim_days']}d emu={plat['emulator_s']}s fpga={plat['fpga_proto_s']}s "
    f"speedup={plat['proto_speedup_vs_sw']}x crossover={plat['crossover_units']}",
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
