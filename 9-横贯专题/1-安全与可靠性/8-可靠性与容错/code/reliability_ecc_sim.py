"""9.1.8 可靠性与容错配套教学示意与定量核算模块（纯 Python 标准库实现）。"""

DATA_POS_72: list[int] = [p for p in range(1, 72) if p & (p - 1)]
GF_PRIME: int = 257


def reliability_metrics(
    unit_mttf_h: float, mttr_h: float, series_nodes: int = 1, parallel_k: int = 1
) -> dict[str, float]:
    """核算单节点 FIT 失效率、稳态可用性、串联集群 MTTF 与独立并联系统可用性。"""
    fit = 1e9 / unit_mttf_h
    unit_avail = unit_mttf_h / (unit_mttf_h + mttr_h)
    series_mttf_h = unit_mttf_h / series_nodes
    parallel_avail = 1.0 - pow(1.0 - unit_avail, parallel_k)
    downtime_min_yr = (1.0 - unit_avail) * 8760.0 * 60.0
    return {
        "fit": fit,
        "unit_avail": unit_avail,
        "downtime_min_yr": downtime_min_yr,
        "series_mttf_h": series_mttf_h,
        "parallel_avail": parallel_avail,
    }


def secded72_encode(data64: int) -> int:
    """将 64 位无符号整数编码为 (72, 64) 扩展汉明单纠双检（SEC-DED）码字。"""
    cw, syn = 0, 0
    for idx, pos in enumerate(DATA_POS_72):
        if (data64 >> idx) & 1:
            cw |= 1 << pos
            syn ^= pos
    for b in range(7):
        if (syn >> b) & 1:
            cw |= 1 << (1 << b)
    return cw | (cw.bit_count() & 1)


def secded72_decode(cw: int) -> tuple[str, int | None]:
    """伴随式解码 (72, 64) 码字，区分零错直通、单比特自动纠正与双比特不可纠报错。"""
    syn = 0
    for pos in range(1, 72):
        if (cw >> pos) & 1:
            syn ^= pos
    odd = cw.bit_count() & 1
    if (syn != 0 and odd == 0) or syn >= 72:
        return ("ded_uncorrectable", None)
    cw ^= (1 << syn) if odd == 1 else 0
    val = sum(((cw >> pos) & 1) << idx for idx, pos in enumerate(DATA_POS_72))
    return ("sec_corrected" if odd == 1 else "ok", val)


def _cauchy_generator(k_data: int, m_parity: int) -> list[list[int]]:
    """在素域 F_257 上构造系统型 (k + m) x k 柯西生成矩阵 [I_k; C]。"""
    if k_data <= 0 or m_parity < 0 or k_data + m_parity > GF_PRIME:
        raise ValueError("invalid (k, m) for F_257")
    mat = [[1 if i == j else 0 for j in range(k_data)] for i in range(k_data)]
    for r in range(m_parity):
        mat.append([pow(k_data + r - j, -1, GF_PRIME) for j in range(k_data)])
    return mat


def rs_erasure_encode(data_shards: list[bytes], m_parity: int) -> list[list[int]]:
    """利用素域 F_257 系统型柯西矩阵将 k 个等长字节分片编码为 k + m 个纠删码分片。"""
    k_data, length = len(data_shards), len(data_shards[0])
    gen = _cauchy_generator(k_data, m_parity)
    out: list[list[int]] = []
    for row in gen:
        shard = [
            sum(row[j] * data_shards[j][col] for j in range(k_data)) % GF_PRIME
            for col in range(length)
        ]
        out.append(shard)
    return out


def rs_erasure_reconstruct(
    surviving: dict[int, list[int]], k_data: int, m_parity: int
) -> list[bytes]:
    """任取 k 个存活分片，在 F_257 上通过高斯消元精确恢复全部 k 个原始数据分片。"""
    gen = _cauchy_generator(k_data, m_parity)
    aug = [gen[i][:] + surviving[i][:] for i in sorted(surviving)[:k_data]]
    for piv in range(k_data):
        swap = next(r for r in range(piv, k_data) if aug[r][piv] != 0)
        aug[piv], aug[swap] = aug[swap], aug[piv]
        inv = pow(aug[piv][piv], -1, GF_PRIME)
        aug[piv] = [(v * inv) % GF_PRIME for v in aug[piv]]
        for r in (r for r in range(k_data) if r != piv and aug[r][piv]):
            aug[r] = [(a - aug[r][piv] * b) % GF_PRIME for a, b in zip(aug[r], aug[piv])]
    return [bytes(aug[j][k_data:]) for j in range(k_data)]


def alu_residue_mul_add(
    a: int, b: int, c: int, mod_base: int = 15, injected_delta: int = 0
) -> tuple[bool, int]:
    """用模 15 残数不变量并行核验乘加器 a * b + c，拦截无 ECC 通路上的静默算术错误。"""
    raw_out = (a * b + c) + injected_delta
    expected_res = (((a % mod_base) * (b % mod_base)) + (c % mod_base)) % mod_base
    return ((raw_out % mod_base) == expected_res, raw_out)


def tmr_reliability(r_module: float, r_voter: float = 1.0) -> float:
    """核算三模冗余（TMR）串联表决器后的系统可靠度 R_v * (3 R^2 - 2 R^3)。"""
    return r_voter * (3.0 * r_module * r_module - 2.0 * pow(r_module, 3))


def young_daly_checkpoint(
    ckpt_cost_s: float, cluster_mttf_s: float, interval_s: float | None = None
) -> dict[str, float]:
    """求解 Young-Daly 最优检查点间隔并核算指定周期下的开销占比与有效算力比。"""
    opt_s = (2.0 * ckpt_cost_s * cluster_mttf_s) ** 0.5
    tau = opt_s if interval_s is None else interval_s
    waste = (ckpt_cost_s / tau) + (tau / (2.0 * cluster_mttf_s))
    return {"opt_interval_s": opt_s, "waste_ratio": waste, "goodput": max(0.0, 1.0 - waste)}
