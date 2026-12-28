"""3.6.3 功能验证与 FPGA 原型教学示意模型（纯标准库实现）。

包含四个核心机理模块
1. 受约束随机验证（CRV）、事务级计分板与功能交叉覆盖率（Cross Coverage）收敛追踪
2. 处理器提交级锁步差分测试（Commit-Level DiffTest）与异步外设中断同步注入
3. 时序不变量（SVA）有界模型检验（BMC）搜寻环形缓冲区指针回绕最短反例波形
4. FPGA K 输入查找表（K-LUT）配置 SRAM 映射、等价性核验与原型/ASIC 经济边界核算
"""
from collections import deque
import math
import random


def _fifo_state_bin(count, depth):
    if count == 0:
        return "empty"
    if count == depth:
        return "full"
    return "partial"


def run_fifo_crv_session(depth, phase_weights, seed=42):
    """运行同步 FIFO 受约束随机测试平台，联动参考计分板并统计 3x4 功能交叉覆盖率。"""
    rng = random.Random(seed)
    dut_buf = [0] * depth
    wr_ptr, rd_ptr, count = 0, 0, 0
    ref_q = deque()
    all_bins = {
        (st, push, pop)
        for st in ("empty", "partial", "full")
        for push in (False, True)
        for pop in (False, True)
    }
    hit_bins = set()
    mismatches = 0

    for cycles, p_push, p_pop in phase_weights:
        for step in range(cycles):
            req_push = rng.random() < p_push
            req_pop = rng.random() < p_pop
            wdata = (step + 17) & 0xFF
            hit_bins.add((_fifo_state_bin(count, depth), req_push, req_pop))

            # DUT 同步读写语义（空态禁读、满态仅在并发读出腾位时允许同拍写入）
            do_pop = req_pop and (count > 0)
            do_push = req_push and (count < depth or do_pop)
            dut_rdata = dut_buf[rd_ptr] if do_pop else None
            if do_pop:
                rd_ptr = (rd_ptr + 1) % depth
            if do_push:
                dut_buf[wr_ptr] = wdata
                wr_ptr = (wr_ptr + 1) % depth
            count += (1 if do_push else 0) - (1 if do_pop else 0)

            # 事务级计分板（Scoreboard）黄金队列比对
            ref_rdata = ref_q.popleft() if req_pop and len(ref_q) > 0 else None
            if req_push and len(ref_q) < depth:
                ref_q.append(wdata)
            if dut_rdata != ref_rdata or count != len(ref_q):
                mismatches += 1

    cov_ratio = len(hit_bins) / len(all_bins)
    return {
        "hit_count": len(hit_bins),
        "total_bins": len(all_bins),
        "cross_cov": round(cov_ratio, 4),
        "missing_bins": sorted(all_bins - hit_bins),
        "mismatches": mismatches,
    }


class GoldenISS:
    """简化的指令集黄金参考模型，支持单步架构指令执行、异步中断与 MMIO 读值注入。"""

    def __init__(self, trap_vector=0x100):
        self.pc = 0x0
        self.regs = [0] * 8
        self.epc = 0x0
        self.trap_vector = trap_vector

    def inject_irq(self):
        self.epc = self.pc
        self.pc = self.trap_vector

    def step(self, inst, mmio_val=None):
        op, rd, rs1, imm_or_rs2 = inst
        if op == "ADDI":
            val = (self.regs[rs1] + imm_or_rs2) & 0xFFFF
        elif op == "ADD":
            val = (self.regs[rs1] + self.regs[imm_or_rs2]) & 0xFFFF
        elif op == "MMIO_LD":
            val = (0 if mmio_val is None else mmio_val) & 0xFFFF
        else:
            raise ValueError(f"Unsupported op {op}")
        if rd != 0:
            self.regs[rd] = val
        retired_pc = self.pc
        self.pc += 4
        return retired_pc, rd, (self.regs[rd] if rd != 0 else 0)


def run_commit_difftest(program_map, rtl_cycle_trace, sync_async_events=True):
    """在指令退休提交点锁步比对 RTL 流水线轨迹与黄金参考模型，定位首个架构状态偏差。"""
    iss = GoldenISS()
    committed = 0
    for cyc, evt in enumerate(rtl_cycle_trace):
        if not evt["valid_commit"]:
            continue  # 流水线停顿气泡或分支冲刷拍不触发架构级锁步比对
        if evt.get("irq_taken", False) and sync_async_events:
            iss.inject_irq()
        inst = program_map[iss.pc]
        mmio_data = evt.get("mmio_data") if sync_async_events else None
        ref_pc, ref_rd, ref_wdata = iss.step(inst, mmio_val=mmio_data)
        committed += 1
        if (evt["pc"], evt["rd"], evt["wdata"]) != (ref_pc, ref_rd, ref_wdata):
            return {
                "pass": False,
                "fail_cycle": cyc,
                "committed": committed,
                "rtl_state": (evt["pc"], evt["rd"], evt["wdata"]),
                "ref_state": (ref_pc, ref_rd, ref_wdata),
            }
    return {"pass": True, "fail_cycle": None, "committed": committed}


def step_ring_fifo_rtl(state, inp, buggy=True):
    """深度为 4 的环形缓冲控制逻辑，buggy=True 时模拟满态指针回绕且并发读写时的计数清零缺陷。"""
    wr_ptr, rd_ptr, full_flag, shadow_cnt = state
    push, pop, hold_mode = inp
    cur_cnt = 4 if full_flag else ((wr_ptr - rd_ptr) % 4)
    do_pop = (pop == 1) and (cur_cnt > 0)
    do_push = (push == 1) and (cur_cnt < 4 or do_pop)

    nxt_wr = (wr_ptr + (1 if do_push else 0)) % 4
    nxt_rd = (rd_ptr + (1 if do_pop else 0)) % 4
    nxt_shadow = shadow_cnt + (1 if do_push else 0) - (1 if do_pop else 0)

    if buggy and full_flag == 1 and wr_ptr == 3 and do_push and do_pop and hold_mode == 1:
        # 触发缺陷，满态且写指针在边界 3 回绕至 0 时遗漏保留 full_flag，误把 4 个有效元素判为空
        nxt_full = 0
    else:
        if do_push and not do_pop:
            nxt_full = 1 if nxt_wr == nxt_rd else 0
        elif do_pop and not do_push:
            nxt_full = 0
        else:
            nxt_full = full_flag
    return (nxt_wr, nxt_rd, nxt_full, nxt_shadow)


def check_ring_fifo_sva(state):
    """SVA 安全不变量断言，RTL 推导出的队列占用数必须始终等于真实驻留元素数 shadow_cnt。"""
    wr_ptr, rd_ptr, full_flag, shadow_cnt = state
    rtl_cnt = 4 if full_flag else ((wr_ptr - rd_ptr) % 4)
    return rtl_cnt == shadow_cnt and 0 <= rtl_cnt <= 4


def bmc_check_invariant(init_state, input_alphabet, step_fn, invariant_fn, max_bound):
    """有界模型检验（BMC），按拍数展开状态转移关系并搜寻违反 SVA 断言的最短反例输入波形。"""
    if not invariant_fn(init_state):
        return {"proven_up_to": 0, "cex_cycle": 0, "cex_trace": [], "explored": 1}

    visited = {init_state}
    frontier = deque([(init_state, [])])
    explored = 1

    while frontier:
        cur_state, trace = frontier.popleft()
        if len(trace) >= max_bound:
            continue
        for inp in input_alphabet:
            nxt_state = step_fn(cur_state, inp)
            explored += 1
            nxt_trace = trace + [inp]
            if not invariant_fn(nxt_state):
                return {
                    "proven_up_to": None,
                    "cex_cycle": len(nxt_trace),
                    "cex_trace": nxt_trace,
                    "bad_state": nxt_state,
                    "explored": explored,
                }
            if nxt_state not in visited:
                visited.add(nxt_state)
                frontier.append((nxt_state, nxt_trace))

    return {
        "proven_up_to": max_bound,
        "cex_cycle": None,
        "cex_trace": None,
        "explored": explored,
    }


def build_klut_sram(k, bool_fn):
    """将任意 K 变量布尔函数编码为 FPGA K-LUT 的 2^K 位配置 SRAM 真值表掩码。"""
    sram_mask = 0
    for addr in range(1 << k):
        inputs = tuple((addr >> bit) & 1 for bit in range(k))
        if bool_fn(*inputs):
            sram_mask |= 1 << addr
    return sram_mask


def eval_klut(sram_mask, inputs):
    """模拟 K-LUT 内部 2^K 选 1 多路选择器树按输入引脚地址检索配置 SRAM 位。"""
    addr = 0
    for bit, val in enumerate(inputs):
        addr |= (val & 1) << bit
    return (sram_mask >> addr) & 1


def evaluate_fpga_asic_tradeoff(workload_cycles, sw_sim_khz, emulator_mhz,
                                fpga_proto_mhz, asic_ghz,
                                nre_asic_usd, unit_asic_usd, unit_fpga_usd):
    """对比四级验证/执行平台的负载运行耗时，并核算定制 ASIC 相对 FPGA 的量产盈亏平衡点。"""
    t_sw_s = workload_cycles / (sw_sim_khz * 1e3)
    t_emu_s = workload_cycles / (emulator_mhz * 1e6)
    t_fpga_s = workload_cycles / (fpga_proto_mhz * 1e6)
    t_asic_s = workload_cycles / (asic_ghz * 1e9)
    crossover_units = math.ceil(nre_asic_usd / (unit_fpga_usd - unit_asic_usd))
    return {
        "sw_sim_hours": round(t_sw_s / 3600.0, 2), "sw_sim_days": round(t_sw_s / 86400.0, 2),
        "emulator_s": round(t_emu_s, 1), "fpga_proto_s": round(t_fpga_s, 1),
        "asic_s": round(t_asic_s, 2), "proto_speedup_vs_sw": round(t_sw_s / t_fpga_s, 1),
        "crossover_units": crossover_units,
    }
