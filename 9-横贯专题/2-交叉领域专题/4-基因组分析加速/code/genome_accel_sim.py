"""9.2.4 基因组分析加速教学示意代码（纯 Python 标准库实现）。

涵盖四个核心跨层加速机制模块
1. 平移汉明距离（SHD）短零游程消除与零假阴性位并行预比对过滤器
2. Myers 机器字位向量差分动态规划编辑距离算法（与二维动态规划真值严格等价）
3. 一维反斜线脉动阵列周期模型与近内存及存储内过滤（PIM / ISP）端到端时间能耗核算器
4. 纳米孔原始离子电流信号归一化量化哈希映射与 ReadUntil 自适应采样富集模拟器
"""
from __future__ import annotations

import math


def classic_dp_edit_distance(ref_slice: str, read: str) -> int:
    """使用经典二维动态规划计算全局莱文斯坦编辑距离（作为严格基准真值）。"""
    m = len(read)
    n = len(ref_slice)
    prev = list(range(n + 1))
    for i in range(1, m + 1):
        curr = [i] + [0] * n
        r_ch = read[i - 1]
        for j in range(1, n + 1):
            cost = 0 if r_ch == ref_slice[j - 1] else 1
            curr[j] = min(
                prev[j - 1] + cost,
                prev[j] + 1,
                curr[j - 1] + 1,
            )
        prev = curr
    return prev[n]


def amend_short_zero_runs(mask: int, width: int, max_zero_run: int = 2) -> int:
    """用纯字长位运算将长度不超过 max_zero_run 的孤立短零段翻转为 1，保留长匹配零段。"""
    if width <= 0 or max_zero_run <= 0:
        return mask
    full = (1 << width) - 1
    h = mask & full
    l1 = ((h << 1) | 1) & full
    r1 = (h >> 1) | (1 << (width - 1))
    z1 = l1 & (~h & full) & r1
    amended = h | z1
    if max_zero_run >= 2 and width >= 2:
        l2 = ((h << 2) | 3) & full
        r2 = (h >> 2) | (3 << max(0, width - 2))
        z2_low = l1 & (~h & full) & (~r1 & full) & r2
        z2_high = l2 & (~l1 & full) & (~h & full) & r1
        amended = amended | z2_low | z2_high
    return amended & full


def shifted_hamming_filter(
    ref_slice: str,
    read: str,
    max_edits: int,
    max_zero_run: int = 2,
) -> dict[str, int | bool]:
    """构建 2e + 1 条平移汉明掩码并执行短零段消除与位与归约，实现零假阴性预过滤。"""
    if max_edits < 0 or max_zero_run not in (0, 1, 2):
        raise ValueError("编辑距离阈值须非负，短零游程消除长度仅支持 0、1 或 2")
    m = len(read)
    n = len(ref_slice)
    if abs(n - m) > max_edits:
        return {
            "passed": False,
            "amended_ones": m,
            "threshold": 0,
            "num_masks": 2 * max_edits + 1,
        }
    if m == 0:
        return {
            "passed": n <= max_edits,
            "amended_ones": 0,
            "threshold": max_edits,
            "num_masks": 2 * max_edits + 1,
        }

    full = (1 << m) - 1
    combined = full
    for shift in range(-max_edits, max_edits + 1):
        h_mask = 0
        for i, r_ch in enumerate(read):
            j = i + shift
            if 0 <= j < n and r_ch != ref_slice[j]:
                h_mask |= 1 << i
        h_amended = amend_short_zero_runs(h_mask, m, max_zero_run)
        combined &= h_amended

    if m > (max_edits + 1) * max_zero_run + max_edits:
        threshold = max_edits * (1 + max_zero_run)
    else:
        threshold = min(m, max_edits + (max_edits + 1) * max_zero_run)

    ones = combined.bit_count()
    return {
        "passed": ones <= threshold,
        "amended_ones": ones,
        "threshold": threshold,
        "num_masks": 2 * max_edits + 1,
    }


def myers_bitvector_edit_distance(ref_slice: str, read: str) -> int:
    """利用 Myers 列垂直差分位向量算法以机器字并行度计算精确全局编辑距离。"""
    m = len(read)
    n = len(ref_slice)
    if m == 0:
        return n
    if n == 0:
        return m

    mask = (1 << m) - 1
    peq: dict[str, int] = {}
    for i, ch in enumerate(read):
        peq[ch] = peq.get(ch, 0) | (1 << i)

    vp = mask
    vn = 0
    curr_dist = m
    msb = 1 << (m - 1)
    for ch in ref_slice:
        eq = peq.get(ch, 0)
        xv = eq | vn
        xh = (((eq & vp) + vp) ^ vp) | eq
        ph = vn | (~(xh | vp) & mask)
        mh = vp & xh
        if ph & msb:
            curr_dist += 1
        elif mh & msb:
            curr_dist -= 1
        ph = ((ph << 1) | 1) & mask
        mh = (mh << 1) & mask
        vp = mh | (~(xv | ph) & mask)
        vn = ph & xv
    return curr_dist


def systolic_anti_diagonal_cycles(
    read_len: int,
    ref_len: int,
    num_pes: int | None = None,
) -> dict[str, int | float]:
    """核算一维线性脉动阵列沿反斜线波前推进序列比对所需的时钟周期数。"""
    if read_len <= 0 or ref_len <= 0:
        raise ValueError("读段长度与参考窗口长度均须为正整数")
    pes = read_len if num_pes is None else num_pes
    if pes <= 0:
        raise ValueError("脉动阵列处理单元数须为正整数")

    scalar_cells = read_len * ref_len
    num_bands = math.ceil(read_len / pes)
    total_cycles = 0
    rem = read_len
    for _ in range(num_bands):
        active = min(pes, rem)
        total_cycles += active + ref_len - 1
        rem -= active

    return {
        "scalar_cells": scalar_cells,
        "systolic_cycles": total_cycles,
        "num_bands": num_bands,
        "cell_parallel_speedup": scalar_cells / total_cycles,
    }


def evaluate_ndp_genome_pipeline(
    raw_reads_gib: float,
    io_pcie_bw_gibs: float,
    nand_internal_bw_gibs: float,
    host_seed_filter_s: float,
    host_dp_s: float,
    dp_accel_factor: float,
    isp_filtered_share: float,
    pim_seed_speedup: float,
    pcie_dram_joule_per_gib: float,
    isp_nand_joule_per_gib: float,
    host_compute_watt: float,
    ndp_compute_watt: float,
) -> dict[str, float]:
    """对比主机全量搬运、纯算力加速受阿姆达尔封顶与存储内加近内存协同的端到端延迟和能耗。"""
    if not (0.0 <= isp_filtered_share < 1.0) or dp_accel_factor <= 0.0 or pim_seed_speedup <= 0.0:
        raise ValueError("过滤比例须在 [0, 1) 内且加速因子须为正数")

    host_io_s = raw_reads_gib / io_pcie_bw_gibs
    base_total_s = host_io_s + host_seed_filter_s + host_dp_s
    dp_share = host_dp_s / base_total_s

    dp_only_s = host_io_s + host_seed_filter_s + (host_dp_s / dp_accel_factor)
    dp_only_speedup = base_total_s / dp_only_s
    amdahl_dp_limit = 1.0 / (1.0 - dp_share)

    surviving_gib = raw_reads_gib * (1.0 - isp_filtered_share)
    isp_scan_s = raw_reads_gib / nand_internal_bw_gibs
    host_surviving_io_s = surviving_gib / io_pcie_bw_gibs
    ndp_io_stage_s = max(isp_scan_s, host_surviving_io_s)
    ndp_seed_s = (host_seed_filter_s * (1.0 - isp_filtered_share)) / pim_seed_speedup
    ndp_dp_s = (host_dp_s * (1.0 - isp_filtered_share)) / dp_accel_factor
    ndp_total_s = ndp_io_stage_s + ndp_seed_s + ndp_dp_s
    ndp_speedup = base_total_s / ndp_total_s

    base_move_j = raw_reads_gib * pcie_dram_joule_per_gib
    base_total_j = base_move_j + base_total_s * host_compute_watt

    ndp_move_j = raw_reads_gib * isp_nand_joule_per_gib + surviving_gib * pcie_dram_joule_per_gib
    ndp_total_j = ndp_move_j + ndp_total_s * ndp_compute_watt

    return {
        "baseline_s": base_total_s,
        "dp_only_s": dp_only_s,
        "dp_only_speedup": dp_only_speedup,
        "amdahl_dp_ceiling": amdahl_dp_limit,
        "ndp_total_s": ndp_total_s,
        "ndp_speedup": ndp_speedup,
        "baseline_joules": base_total_j,
        "ndp_joules": ndp_total_j,
        "energy_reduction_factor": base_total_j / ndp_total_j,
    }


def kmer_expected_current_pa(kmer: str) -> float:
    """生成教学示意的纳米孔 k-mer 理想离子电流均值（范围约 65 至 125 皮安）。"""
    weights = {"A": 0, "C": 1, "G": 2, "T": 3}
    code = 0
    for ch in kmer:
        code = code * 4 + weights[ch]
    max_code = max(1, (4 ** len(kmer)) - 1)
    return 65.0 + 60.0 * (code / max_code)


def quantize_normalized_events(
    events_pa: list[float],
    quant_bits: int = 4,
    clip_z: float = 2.5,
) -> list[int]:
    """对事件电流序列做零均值单位方差归一化以消除孔间物理漂移，并标量量化为离散整数桶。"""
    if len(events_pa) < 2:
        raise ValueError("事件序列长度至少为 2 方可执行统计归一化")
    mean_v = sum(events_pa) / len(events_pa)
    var_v = sum((x - mean_v) ** 2 for x in events_pa) / len(events_pa)
    std_v = math.sqrt(var_v) if var_v > 1e-12 else 1.0

    levels = (1 << quant_bits) - 1
    bins: list[int] = []
    for x in events_pa:
        z = (x - mean_v) / std_v
        z_clipped = min(clip_z, max(-clip_z, z))
        ratio = (z_clipped + clip_z) / (2.0 * clip_z)
        bins.append(int(round(ratio * levels)))
    return bins


def build_signal_hash_index(
    ref_seq: str,
    kmer_len: int = 5,
    seed_events: int = 6,
    norm_window: int = 32,
    quant_bits: int = 4,
) -> set[tuple[int, ...]]:
    """将参考基因组正向转换为预期电流序列，按滑动归一化窗口提取量化信号哈希种子集合。"""
    events = [
        kmer_expected_current_pa(ref_seq[i : i + kmer_len])
        for i in range(len(ref_seq) - kmer_len + 1)
    ]
    if len(events) < norm_window or norm_window < seed_events:
        raise ValueError("参考序列生成的电流事件数须不小于归一化窗口长度")

    index: set[tuple[int, ...]] = set()
    step = max(1, norm_window // 4)
    for start in range(0, len(events) - norm_window + 1, step):
        q_bins = quantize_normalized_events(events[start : start + norm_window], quant_bits)
        for j in range(len(q_bins) - seed_events + 1):
            index.add(tuple(q_bins[j : j + seed_events]))
    return index


def segment_raw_squiggle(
    raw_samples_pa: list[float],
    samples_per_event: int = 9,
) -> list[float]:
    """将高频采样的原始皮安电流波形按驻留台阶分割归约为事件均值序列。"""
    if samples_per_event <= 0 or len(raw_samples_pa) < samples_per_event:
        raise ValueError("原始采样点数须至少覆盖一个完整事件台阶")
    num_events = len(raw_samples_pa) // samples_per_event
    events: list[float] = []
    for e_idx in range(num_events):
        chunk = raw_samples_pa[e_idx * samples_per_event : (e_idx + 1) * samples_per_event]
        events.append(sum(chunk) / samples_per_event)
    return events


def classify_raw_signal_prefix(
    raw_samples_pa: list[float],
    host_index: set[tuple[int, ...]],
    samples_per_event: int = 9,
    seed_events: int = 6,
    quant_bits: int = 4,
    min_seed_hits: int = 4,
) -> dict[str, int | bool]:
    """直接对穿孔前缀原始电流信号执行分割、归一化、量化哈希查表，判定是否反转电压弹出宿主分子。"""
    events = segment_raw_squiggle(raw_samples_pa, samples_per_event)
    q_bins = quantize_normalized_events(events, quant_bits)
    hits = 0
    total_seeds = max(0, len(q_bins) - seed_events + 1)
    for j in range(total_seeds):
        if tuple(q_bins[j : j + seed_events]) in host_index:
            hits += 1
    eject_host = hits >= min_seed_hits
    return {
        "num_events": len(events),
        "seed_hits": hits,
        "total_seeds": total_seeds,
        "eject_host": eject_host,
    }


def evaluate_read_until_enrichment(
    molecule_len_bp: float,
    pore_speed_bps: float,
    target_fraction: float,
    decision_latency_s: float,
    unblock_s: float = 0.20,
    capture_gap_s: float = 0.50,
    target_fnr: float = 0.04,
    host_fpr: float = 0.02,
    num_pores: int = 512,
) -> dict[str, float]:
    """核算纳米孔阵列在给定自适应采样决策延迟下的靶标病原体有效碱基吞吐与富集倍数。"""
    if molecule_len_bp <= 0.0 or pore_speed_bps <= 0.0 or not (0.0 < target_fraction < 1.0):
        raise ValueError("分子长度与穿孔速率须为正，靶标占比须位于 (0, 1) 开区间")

    full_seq_s = molecule_len_bp / pore_speed_bps
    base_cycle_s = full_seq_s + capture_gap_s
    base_target_bps = num_pores * (target_fraction * molecule_len_bp) / base_cycle_s

    if decision_latency_s >= full_seq_s:
        return {
            "full_seq_s": full_seq_s,
            "prefix_bp_before_eject": molecule_len_bp,
            "mean_cycle_s": base_cycle_s,
            "baseline_target_bps": base_target_bps,
            "read_until_target_bps": base_target_bps,
            "enrichment_factor": 1.0,
        }

    keep_prob = target_fraction * (1.0 - target_fnr) + (1.0 - target_fraction) * host_fpr
    reject_cycle_s = decision_latency_s + unblock_s + capture_gap_s
    mean_cycle_s = keep_prob * base_cycle_s + (1.0 - keep_prob) * reject_cycle_s
    ru_target_bps = (
        num_pores * (target_fraction * (1.0 - target_fnr) * molecule_len_bp) / mean_cycle_s
    )
    enrichment = ru_target_bps / base_target_bps

    return {
        "full_seq_s": full_seq_s,
        "prefix_bp_before_eject": decision_latency_s * pore_speed_bps,
        "mean_cycle_s": mean_cycle_s,
        "baseline_target_bps": base_target_bps,
        "read_until_target_bps": ru_target_bps,
        "enrichment_factor": enrichment,
    }
