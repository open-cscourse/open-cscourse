"""验证 9.1.8 可靠性与容错配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import itertools
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import reliability_ecc_sim as res

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 可靠性指标、MTTR 缩短杠杆与万卡串联集群 MTTF 坍塌核算
m_manual = res.reliability_metrics(unit_mttf_h=50_000.0, mttr_h=5.0, series_nodes=10_000, parallel_k=2)
m_double_mttf = res.reliability_metrics(unit_mttf_h=100_000.0, mttr_h=5.0)
m_fast_mttr = res.reliability_metrics(unit_mttf_h=50_000.0, mttr_h=0.5)
report(
    "availability_and_cluster_mttf",
    abs(m_manual["fit"] - 20_000.0) < 1e-6
    and abs(m_manual["series_mttf_h"] - 5.0) < 1e-9
    and abs(m_manual["downtime_min_yr"] - 52.5547) < 0.01
    and abs(m_double_mttf["downtime_min_yr"] - 26.2787) < 0.01
    and abs(m_fast_mttr["downtime_min_yr"] - 5.2559) < 0.01
    and m_manual["parallel_avail"] > 0.9999999,
    f"series_mttf={m_manual['series_mttf_h']}h fast_mttr_down={m_fast_mttr['downtime_min_yr']:.2f}min/yr",
)

# 2. 三模冗余（TMR）可靠度提升、R < 0.5 恶化翻转点与表决器单点上限
r_high = res.tmr_reliability(0.99)
r_mid = res.tmr_reliability(0.50)
r_low = res.tmr_reliability(0.40)
r_voted = res.tmr_reliability(0.99, r_voter=0.98)
report(
    "tmr_reliability_crossover",
    r_high > 0.9997
    and abs(r_mid - 0.50) < 1e-12
    and r_low < 0.40
    and abs(r_low - 0.352) < 1e-12
    and r_voted < 0.98,
    f"tmr(0.99)={r_high:.6f} tmr(0.40)={r_low:.3f} with_voter={r_voted:.6f}",
)

# 3. (72, 64) 扩展汉明单纠双检码（SEC-DED）穷举全 72 位单错纠正与全 2556 种双错检出
sample64 = 0xCAFE_BABE_DEAD_BEEF
cw0 = res.secded72_encode(sample64)
st0, val0 = res.secded72_decode(cw0)
sec_all_ok = all(
    res.secded72_decode(cw0 ^ (1 << i)) == ("sec_corrected", sample64) for i in range(72)
)
ded_all_ok = all(
    res.secded72_decode(cw0 ^ (1 << i) ^ (1 << j)) == ("ded_uncorrectable", None)
    for i, j in itertools.combinations(range(72), 2)
)
report(
    "secded_72_64_exhaustive",
    st0 == "ok" and val0 == sample64 and sec_all_ok and ded_all_ok,
    "72/72 1-bit corrected, 2556/2556 2-bit detected without miscorrection",
)

# 4. 素域柯西矩阵 (10, 4) 里德-所罗门纠删码穷举全部 C(14, 4)=1001 种四盘同时损毁恢复
k_d, m_p = 10, 4
orig_shards = [bytes([(17 * s + 31 * b) % 256 for b in range(8)]) for s in range(k_d)]
all_shards = res.rs_erasure_encode(orig_shards, m_p)
erasure_ok = True
for lost in itertools.combinations(range(k_d + m_p), m_p):
    lost_set = set(lost)
    surv = {idx: all_shards[idx] for idx in range(k_d + m_p) if idx not in lost_set}
    if res.rs_erasure_reconstruct(surv, k_d, m_p) != orig_shards:
        erasure_ok = False
        break
report(
    "rs_cauchy_10_4_exhaustive_1001",
    erasure_ok,
    "1001/1001 4-shard simultaneous erasures reconstructed byte-for-byte",
)

# 5. 模 15 算术残数校验拦截 ALU 内部任意单比特权重（+-2^k）静默算术错误
a_val, b_val, c_val = 98_765_431, 45_678_913, 12_345_679
clean_pass, clean_res = res.alu_residue_mul_add(a_val, b_val, c_val, mod_base=15, injected_delta=0)
single_bit_caught = all(
    (not res.alu_residue_mul_add(a_val, b_val, c_val, 15, 1 << bit)[0])
    and (not res.alu_residue_mul_add(a_val, b_val, c_val, 15, -(1 << bit))[0])
    for bit in range(64)
)
report(
    "alu_residue_sdc_detection",
    clean_pass and clean_res == a_val * b_val + c_val and single_bit_caught,
    "clean pass and 128/128 +-2^k silent arithmetic errors caught",
)

# 6. Young-Daly 最优检查点周期 U 形曲线验证与同步落盘对比异步内存快照收益
mttf_s = 5.0 * 3600.0  # 18000 s
sync_opt = res.young_daly_checkpoint(ckpt_cost_s=120.0, cluster_mttf_s=mttf_s)
sync_too_freq = res.young_daly_checkpoint(ckpt_cost_s=120.0, cluster_mttf_s=mttf_s, interval_s=300.0)
sync_too_rare = res.young_daly_checkpoint(ckpt_cost_s=120.0, cluster_mttf_s=mttf_s, interval_s=9000.0)
async_opt = res.young_daly_checkpoint(ckpt_cost_s=3.0, cluster_mttf_s=mttf_s)
report(
    "young_daly_checkpoint_optimum",
    sync_opt["goodput"] > sync_too_freq["goodput"]
    and sync_opt["goodput"] > sync_too_rare["goodput"]
    and abs(sync_opt["opt_interval_s"] - 2078.46) < 0.1
    and abs(sync_opt["goodput"] - 0.88453) < 1e-4
    and abs(async_opt["opt_interval_s"] - 328.63) < 0.1
    and abs(async_opt["goodput"] - 0.98174) < 1e-4,
    f"sync_goodput={sync_opt['goodput']:.2%} async_goodput={async_opt['goodput']:.2%}",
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
