"""验证 1.2.6 模拟器与仿真配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import sim_engine as se

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


def load_sum_program(mem, n_elems=40, data_base=0x2000):
    """在稀疏内存中装载含 32 位标准指令与 16 位压缩指令 C.ADDI 的数组求和程序。"""
    for i in range(n_elems):
        mem.store_u32(data_base + i * 4, i + 1)
    pc = 0
    # x0 写入测试（应保持恒零）、x1=ptr, x2=end, x3=sum
    for word in (
        se.encode_addi(0, 0, 99),                      # 0x00: addi x0, x0, 99 (x0 恒为 0)
        se.encode_addi(1, 0, data_base & 0xFFF),       # 0x04: addi x1, x0, 0 (稍后加上高位或直接用 0x400)
    ):
        mem.store_u32(pc, word)
        pc += 4
    # 重新从 0x00 编排紧凑程序，数据放在 0x0400（12 位正立即数直达，独立于代码区）
    mem.pages.clear()
    arr_base = 0x0400
    for i in range(n_elems):
        mem.store_u32(arr_base + i * 4, i + 1)
    pc = 0
    insts_entry = [
        (4, se.encode_addi(0, 0, 123)),                   # 0x00: 试图改写 x0，硬件不变量保持 x0 == 0
        (4, se.encode_addi(1, 0, arr_base)),              # 0x04: x1 = arr_base
        (4, se.encode_addi(2, 0, arr_base + n_elems * 4)),# 0x08: x2 = arr_end
        (4, se.encode_addi(3, 0, 0)),                     # 0x0C: x3 = sum = 0
    ]
    # 循环体入口 0x10：含 16 位压缩指令 C.ADDI x1, 4（步进 2 字节！）
    insts_loop = [
        (4, se.encode_lw(4, 1, 0)),                       # 0x10: lw x4, 0(x1)
        (4, se.encode_add(3, 3, 4)),                      # 0x14: add x3, x3, x4
        (2, se.encode_c_addi(1, 4)),                      # 0x18: c.addi x1, 4 (16-bit RV32C!)
        (4, se.encode_bne(1, 2, 0x10 - 0x1A)),            # 0x1A: bne x1, x2, -10 (跳回 0x10)
    ]
    # 出口基本块 0x1E：打印 sum 并调用 exit(93)
    insts_exit = [
        (4, se.encode_add(10, 3, 0)),                     # 0x1E: add a0, x3, x0
        (4, se.encode_addi(17, 0, 1)),                    # 0x22: addi a7, x0, 1 (print_int)
        (4, se.encode_ecall()),                           # 0x26: ecall
        (4, se.encode_addi(17, 0, 93)),                   # 0x2A: addi a7, x0, 93 (exit)
        (4, se.encode_ecall()),                           # 0x2E: ecall
    ]
    for width, code in insts_entry + insts_loop + insts_exit:
        if width == 2:
            mem.store_u16(pc, code)
        else:
            mem.store_u32(pc, code)
        pc += width


# 1. RV32I/C 逐条解释器、x0 恒零不变量、稀疏按需建页与用户态 ecall 代理
mem1 = se.SparsePageMemory()
load_sum_program(mem1, n_elems=40)
sim1 = se.MiniRV32Sim(mem=mem1, full_system=False)
total_insts1 = sim1.run_interpret()
expected_sum = 40 * 41 // 2  # 820
report(
    "rv32ic_interpreter_and_syscall",
    sim1.halted
    and sim1.regs[0] == 0
    and sim1.out_stream == [expected_sum]
    and len(mem1.pages) == 1
    and sim1.decode_count == total_insts1 == 169,
    f"sum={sim1.out_stream} pages={len(mem1.pages)} insts={total_insts1} decodes={sim1.decode_count}",
)

# 2. 全系统特权级陷入与外设 MMIO 内存映射回调
mem2 = se.SparsePageMemory()
uart_tx = []
mem2.register_mmio(0x10000000, 0x100, lambda rw, off, val: uart_tx.append((off, val)) if rw == "W" else 1)
# x5 = 0x10000000 (借内存加载高地址), sw 'A'(65) -> 0(x5), 然后 ecall 陷入 mtvec=0x8000
mem2.store_u32(0x100, 0x10000000)
mem2.store_u32(0x00, se.encode_lw(5, 0, 0x100))
mem2.store_u32(0x04, se.encode_addi(6, 0, 65))
mem2.store_u32(0x08, se.encode_sw(6, 5, 0))
mem2.store_u32(0x0C, se.encode_ecall())
sim2 = se.MiniRV32Sim(mem=mem2, full_system=True, mtvec=0x8000)
for _ in range(4):
    sim2.step_interpret()
report(
    "full_system_mmio_and_trap",
    uart_tx == [(0, 65)] and sim2.priv == "M" and sim2.mepc == 0x0C and sim2.pc == 0x8000,
    f"uart_tx={uart_tx} priv={sim2.priv} mepc={sim2.mepc:#x} pc={sim2.pc:#x}",
)

# 3. 动态二进制翻译基本块缓存与块链接（Block Chaining）：169 条动态指令仅译码 17 次，38 次循环回边直接块链接跳转
mem3 = se.SparsePageMemory()
load_sum_program(mem3, n_elems=40)
sim3 = se.MiniRV32Sim(mem=mem3, full_system=False)
dbt = se.BlockCacheEngine(sim3)
total_insts3 = dbt.run_dbt()
report(
    "dbt_block_cache_and_chaining",
    sim3.out_stream == [expected_sum]
    and total_insts3 == 169
    and sim3.decode_count == 17
    and dbt.chained_jumps == 38
    and dbt.cache_lookups == 4,
    f"insts={total_insts3} decodes={sim3.decode_count}(vs 169) lookups={dbt.cache_lookups} chained={dbt.chained_jumps}",
)

# 4. 自修改代码（SMC）写入代码页时自动按页失效翻译缓存并重译码出新语义
mem4 = se.SparsePageMemory()
mem4.store_u32(0x00, se.encode_addi(10, 0, 7))
mem4.store_u32(0x04, se.encode_addi(17, 0, 93))
mem4.store_u32(0x08, se.encode_ecall())
sim4 = se.MiniRV32Sim(mem=mem4)
dbt4 = se.BlockCacheEngine(sim4)
dbt4.run_dbt()
first_a0 = sim4.regs[10]
# 模拟目标机往代码页 0x00 写入新指令 addi a0, x0, 42，验证缓存块已被钩子自动清除
mem4.store_u32(0x00, se.encode_addi(10, 0, 42))
cache_cleared = (0x00 not in dbt4.code_cache)
sim4.pc, sim4.halted = 0x00, False
dbt4.run_dbt()
report(
    "dbt_self_modifying_invalidation",
    first_a0 == 7 and cache_cleared and sim4.regs[10] == 42,
    f"first_a0={first_a0} cache_cleared={cache_cleared} patched_a0={sim4.regs[10]}",
)

# 5. 离散事件驱动异构 SoC 仿真（GVSoC 机理）：计算与 DMA 异步重叠、总线争用排队及零空闲拍跳跃
soc = se.EventDrivenSoCSim()
# t=0: 计算簇核发起 Tile0 计算（28 拍），同时 DMA 发起 128B 后台预取（带宽 4B/拍 = 32 拍）
soc.schedule(28, lambda: soc.trace.append((soc.now, "cluster_tile0_done", 0)))
soc.request_bus_transfer("dma_prefetch_tile1", bytes_len=128, bw_bytes_per_cyc=4, on_done=None)
# t=10: 主控核发起 24B 总线读（需 6 拍），因总线被 DMA 占用至 t=32，自动排队顺延 22 拍至 t=38 完成
soc.schedule(10, lambda: soc.request_bus_transfer("fc_ctrl_read", bytes_len=24, bw_bytes_per_cyc=4, on_done=None))
final_cyc = soc.run_until_idle()
fc_entry = [e for e in soc.trace if e[1] == "fc_ctrl_read"][0]
report(
    "gvsoc_discrete_event_overlap",
    final_cyc == 38
    and soc.events_processed == 4
    and fc_entry == (38, "fc_ctrl_read", 22),
    f"final_cyc={final_cyc} events={soc.events_processed} trace={soc.trace}",
)

# 6. SimPoint 阶段性采样与检查点预热（Warm-up）：对比无预热冷启动失真与预热加权高精度还原
# 构造全长 640 步的两阶段访存流：75% 比例为紧凑循环热点（4 个缓存行复用），25% 比例为流式扫描（步长 64B 全缺失）
hot_loop = [(i % 4) * 64 for i in range(480)]
stream_scan = [(100 + i) * 64 for i in range(160)]
full_addrs = hot_loop + stream_scan
true_cpi = se.measure_window_cpi(full_addrs, num_sets=16, warmup=0, measure=len(full_addrs))

# BBV 距离校验：相同阶段向量距离接近 0，跨阶段向量距离显著大于 1
d_same = se.compute_bbv_l1_dist({"BB1": 0.9, "BB2": 0.1}, {"BB1": 0.88, "BB2": 0.12})
d_diff = se.compute_bbv_l1_dist({"BB1": 0.9, "BB2": 0.1}, {"BB3": 1.0})

rep_slices = [
    (0.75, hot_loop[64:160]),     # 热点阶段代表切片（权重 0.75）
    (0.25, stream_scan[16:112]),  # 流式阶段代表切片（权重 0.25）
]
cold_est = se.estimate_sampled_cpi(rep_slices, num_sets=16, warmup=0, measure=16)
warm_est = se.estimate_sampled_cpi(rep_slices, num_sets=16, warmup=16, measure=16)
cold_err = abs(cold_est - true_cpi) / true_cpi
warm_err = abs(warm_est - true_cpi) / true_cpi
report(
    "simpoint_bbv_and_warmup_cpi",
    d_same < 0.05
    and d_diff > 1.5
    and cold_err > 0.25
    and warm_err < 0.03,
    f"true_cpi={true_cpi:.3f} cold_est={cold_est:.3f}(err={cold_err:.1%}) warm_est={warm_est:.3f}(err={warm_err:.1%})",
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
