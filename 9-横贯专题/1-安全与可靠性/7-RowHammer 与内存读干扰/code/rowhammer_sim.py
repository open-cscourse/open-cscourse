"""9.1.7 RowHammer 与内存读干扰教学示意代码（纯 Python 标准库实现）。"""
import math


def window_activation_budget(
    t_refw_ms: float = 64.0, t_rc_ns: float = 46.0, ref_cmds: int = 8192, t_rfc_ns: float = 350.0
) -> int:
    """核算单个存储体在一个刷新窗口内扣除周期刷新停顿后的最大行激活次数。"""
    active_ns = t_refw_ms * 1e6 - ref_cmds * t_rfc_ns
    return max(0, int(active_ns // t_rc_ns))


def simulate_disturbance_flip(
    events: list[tuple[int, float]], n_rh: int = 10_000,
    t_ras_ns: float = 35.0, alpha_press: float = 0.08, relay_d2: float = 0.12, anti_cell: bool = False,
) -> dict[str, object]:
    """模拟单刷新窗口内受害单元在字线开关、RowPress 长开与距离 2 接力下的电荷流失与翻转。"""
    leak, has_d1 = 0.0, any(abs(d) == 1 for d, _ in events)
    for dist, t_on_ns in events:
        eff = 1.0 + alpha_press * max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        if abs(dist) == 1 or (abs(dist) == 2 and has_d1):
            leak += (eff if abs(dist) == 1 else relay_d2 * eff) / n_rh
    flipped, init_bit = leak >= 1.0, (0 if anti_cell else 1)
    return {"charge_margin": max(0.0, 1.0 - leak), "flipped": flipped,
            "bit": (init_bit, (1 - init_bit) if flipped else init_bit)}


def trr_fixed_table_audit(
    aggressor_seq: list[int], table_slots: int = 16, ref_period: int = 160
) -> dict[str, int]:
    """模拟定长最近最少使用替换的芯片内黑盒 TRR 在多行诱饵敲击下的漏刷累积次数。"""
    table: dict[int, int] = {}
    lru: list[int] = []
    unmitigated: dict[int, int] = {}
    peak_unmitigated = 0
    for idx, row in enumerate(aggressor_seq, start=1):
        unmitigated[row] = unmitigated.get(row, 0) + 1
        peak_unmitigated = max(peak_unmitigated, unmitigated[row])
        if row in table:
            table[row] += 1
            lru.remove(row)
            lru.append(row)
        else:
            if len(table) >= table_slots:
                old = lru.pop(0)
                del table[old]
            table[row] = 1
            lru.append(row)
        if idx % ref_period == 0 and table:
            top_row = max(table, key=lambda r: table[r])
            del table[top_row]
            lru.remove(top_row)
            unmitigated[top_row] = 0
    return {"peak_unmitigated": peak_unmitigated, "tracked_rows": len(table)}


def graphene_misra_gries_guard(seq: list[int], t: int, w_max: int) -> dict[str, int]:
    """基于 Misra-Gries 频繁项与溢出保底计数器实现窗口内零漏报确定性预防补刷。"""
    slots, table, gap, spill, peak, refs = max(1, w_max // t), {}, {}, 0, 0, 0
    for row in seq[:w_max]:
        gap[row] = gap.get(row, 0) + 1
        evict = next((r for r, c in table.items() if c == spill), None)
        if row in table: table[row] += 1
        elif len(table) < slots or evict is not None:
            if len(table) >= slots and evict is not None: del table[evict]
            table[row] = spill + 1
        else: spill += 1
        if table.get(row, -1) > 0 and table[row] % t == 0: refs, gap[row] = refs + 1, 0
        peak = max(peak, gap[row])
    return {"num_slots": slots, "spill": spill, "refreshes": refs, "max_gap": peak}


def graphene_sram_compare(
    banks: int, rows_per_bank: int, max_acts_window: int, threshold_t: int
) -> dict[str, int]:
    """对比全行独立计数表与 Graphene 紧凑流计数表所需的片上 SRAM 字节容量。"""
    count_bits = max(1, math.ceil(math.log2(threshold_t + 1)))
    full_bits = banks * rows_per_bank * count_bits
    slots = max(1, max_acts_window // threshold_t)
    row_id_bits = max(1, math.ceil(math.log2(rows_per_bank)))
    win_count_bits = max(1, math.ceil(math.log2(max_acts_window + 1)))
    graphene_bits = banks * (slots * (row_id_bits + win_count_bits) + count_bits)
    return {"full_bytes": math.ceil(full_bits / 8), "graphene_bytes": math.ceil(graphene_bits / 8)}


def para_required_prob(
    n_rh: int,
    target_fail_prob: float = 1e-15,
    years: float = 5.0,
    t_refw_ms: float = 64.0,
    blast_neighbors: int = 2,
) -> dict[str, float]:
    """计算无状态概率防护 PARA 达到给定年限可靠性指标所需的补刷概率 p 与额外激活占比。"""
    total_windows = (years * 365.25 * 86400.0 * 1000.0) / t_refw_ms
    per_win_budget = target_fail_prob / total_windows
    p = 1.0 - math.exp(math.log(per_win_budget) / n_rh)
    return {"prob_p": p, "extra_act_ratio": blast_neighbors * p}


def blockhammer_time_throttle(
    events: list[tuple[int, float]],
    throttle_limit: float,
    t_ras_ns: float = 35.0,
    alpha_press: float = 0.08,
) -> set[int]:
    """将行激活次数与长开导通时长折算为等效干扰负载，识别需在调度层主动节流的高危行。"""
    loads: dict[int, float] = {}
    for row, t_on_ns in events:
        extra_on = max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        loads[row] = loads.get(row, 0.0) + (1.0 + alpha_press * extra_on)
    return {r for r, load in loads.items() if load >= throttle_limit}
