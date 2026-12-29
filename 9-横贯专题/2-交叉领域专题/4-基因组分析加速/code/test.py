"""验证 9.2.4 基因组分析加速配套代码功能与正文逐字一致性 python3 test.py"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import genome_accel_sim as gas

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


rng = random.Random(20260924)
ALPHABET = ("A", "C", "G", "T")


def rand_dna(length: int) -> str:
    return "".join(rng.choice(ALPHABET) for _ in range(length))


def mutate_dna(seq: str, num_ops: int) -> str:
    s = list(seq)
    for _ in range(num_ops):
        op = rng.choice(("sub", "ins", "del"))
        if op == "sub" and s:
            pos = rng.randrange(len(s))
            alts = [b for b in ALPHABET if b != s[pos]]
            s[pos] = rng.choice(alts)
        elif op == "ins":
            pos = rng.randrange(len(s) + 1)
            s.insert(pos, rng.choice(ALPHABET))
        elif op == "del" and len(s) > 1:
            pos = rng.randrange(len(s))
            s.pop(pos)
    return "".join(s)


# 1. 平移汉明距离（SHD）预过滤器零假阴性不变量与高假阳性拦截率检验
false_negatives = 0
true_positives_checked = 0
for _ in range(400):
    base_read = rand_dna(64)
    cand_ref = mutate_dna(base_read, rng.randint(0, 3))
    ed = gas.classic_dp_edit_distance(cand_ref, base_read)
    if ed <= 3:
        true_positives_checked += 1
        res = gas.shifted_hamming_filter(cand_ref, base_read, max_edits=3, max_zero_run=2)
        if not res["passed"]:
            false_negatives += 1

# 构造交替短匹配段对抗样本（长度 1 与 2 的短零段夹在编辑错误之间）
adv_read = "ACGT" * 16
adv_ref = "TC" + "GT" + "A" + adv_read[5:63]  # 含替换与缺失但总编辑距离 <= 3
adv_ed = gas.classic_dp_edit_distance(adv_ref, adv_read)
adv_res = gas.shifted_hamming_filter(adv_ref, adv_read, max_edits=3, max_zero_run=2)
if adv_ed <= 3 and not adv_res["passed"]:
    false_negatives += 1

random_rejected = 0
num_random_pairs = 400
for _ in range(num_random_pairs):
    r1 = rand_dna(64)
    r2 = rand_dna(64)
    if gas.classic_dp_edit_distance(r2, r1) > 3:
        res = gas.shifted_hamming_filter(r2, r1, max_edits=3, max_zero_run=2)
        if not res["passed"]:
            random_rejected += 1
rejection_rate = random_rejected / num_random_pairs

report(
    "shd_zero_false_negative_and_high_rejection",
    true_positives_checked >= 250
    and false_negatives == 0
    and rejection_rate > 0.98,
    f"tp_checked={true_positives_checked} fn={false_negatives} "
    f"rand_reject={rejection_rate*100:.2f}%",
)

# 2. Myers 64 位机器字位向量差分算法与经典二维动态规划 100% 逐一等价验证
myers_mismatches = 0
total_myers_pairs = 0
edge_pairs = [
    ("", ""),
    ("A", ""),
    ("", "T"),
    ("ACGT", "ACGT"),
    ("AAAA", "TTTT"),
    ("ACGT" * 16, "ACGT" * 16),
    ("A" + "CGT" * 21, "CGT" * 21 + "T"),
]
for ref_s, rd_s in edge_pairs:
    total_myers_pairs += 1
    if gas.myers_bitvector_edit_distance(ref_s, rd_s) != gas.classic_dp_edit_distance(ref_s, rd_s):
        myers_mismatches += 1

for _ in range(500):
    m_len = rng.choice((1, 7, 16, 31, 63, 64, 96))
    n_len = max(1, m_len + rng.randint(-5, 8))
    rd_s = rand_dna(m_len)
    ref_s = rand_dna(n_len) if rng.random() < 0.5 else mutate_dna(rd_s, rng.randint(0, 12))
    total_myers_pairs += 1
    if gas.myers_bitvector_edit_distance(ref_s, rd_s) != gas.classic_dp_edit_distance(ref_s, rd_s):
        myers_mismatches += 1

report(
    "myers_bitvector_exact_dp_equivalence",
    myers_mismatches == 0 and total_myers_pairs >= 507,
    f"pairs_verified={total_myers_pairs} mismatches={myers_mismatches}",
)

# 3. 一维反斜线波前脉动阵列周期数与分条带扩展检验（150 bp 读段对 160 bp 参考窗口）
sys_full = gas.systolic_anti_diagonal_cycles(read_len=150, ref_len=160, num_pes=150)
sys_tiled = gas.systolic_anti_diagonal_cycles(read_len=150, ref_len=160, num_pes=64)
report(
    "systolic_anti_diagonal_wavefront_cycles",
    int(sys_full["scalar_cells"]) == 24000
    and int(sys_full["systolic_cycles"]) == 309
    and int(sys_tiled["num_bands"]) == 3
    and float(sys_full["cell_parallel_speedup"]) > 77.0,
    f"scalar={sys_full['scalar_cells']} full_pe_cycles={sys_full['systolic_cycles']} "
    f"speedup={sys_full['cell_parallel_speedup']:.2f}x",
)

# 4. 阿姆达尔定律下纯算力加速封顶 vs 存储内（ISP）与近内存（PIM）协同加速及焦耳能耗骤降
# 300 GiB 原始读段，外部 PCIe/I/O 有效带宽 6.0 GiB/s（50 s），主机种子过滤 70 s，主机动态规划 80 s（总计 200 s）
# 纯算力将 DP 加速 100 倍仅得 200 / 120.8 = 1.6556x（受阿姆达尔上限 2.50x 封顶）
# SSD 内部多通道闪存聚合带宽 24.0 GiB/s 原位拦截 85% 读段，HBM 近内存将幸存种子过滤提速 8 倍
ndp_res = gas.evaluate_ndp_genome_pipeline(
    raw_reads_gib=300.0,
    io_pcie_bw_gibs=6.0,
    nand_internal_bw_gibs=24.0,
    host_seed_filter_s=70.0,
    host_dp_s=80.0,
    dp_accel_factor=100.0,
    isp_filtered_share=0.85,
    pim_seed_speedup=8.0,
    pcie_dram_joule_per_gib=96.0,
    isp_nand_joule_per_gib=10.0,
    host_compute_watt=220.0,
    ndp_compute_watt=65.0,
)
report(
    "ndp_isp_vs_amdahl_data_movement_wall",
    abs(ndp_res["baseline_s"] - 200.0) < 1e-9
    and abs(ndp_res["amdahl_dp_ceiling"] - (5.0 / 3.0)) < 1e-9
    and ndp_res["dp_only_speedup"] < 1.67
    and ndp_res["ndp_speedup"] > 14.0
    and ndp_res["energy_reduction_factor"] > 8.5,
    f"dp100x_speedup={ndp_res['dp_only_speedup']:.2f}x "
    f"amdahl_ceil={ndp_res['amdahl_dp_ceiling']:.2f}x "
    f"ndp_speedup={ndp_res['ndp_speedup']:.2f}x "
    f"energy_drop={ndp_res['energy_reduction_factor']:.2f}x",
)

# 5. 纳米孔原始电流阶梯归一化消除孔间漂移与量化信号哈希宿主识别检验
host_genome = rand_dna(600)
pathogen_genome = rand_dna(600)
host_sig_idx = gas.build_signal_hash_index(
    host_genome, kmer_len=5, seed_events=6, norm_window=32, quant_bits=4
)

# 模拟一条从宿主基因组位置 120 穿孔的前缀（32 个事件台阶，叠加 +14 pA 基线漂移、1.15 倍增益漂移与高斯测量噪声）
host_prefix_seq = host_genome[120 : 120 + 32 + 4]
host_raw_samples: list[float] = []
for pos in range(32):
    ideal_pa = gas.kmer_expected_current_pa(host_prefix_seq[pos : pos + 5])
    drifted_pa = 14.0 + 1.15 * ideal_pa
    for _ in range(9):
        host_raw_samples.append(drifted_pa + rng.gauss(0.0, 0.35))

patho_prefix_seq = pathogen_genome[80 : 80 + 32 + 4]
patho_raw_samples: list[float] = []
for pos in range(32):
    ideal_pa = gas.kmer_expected_current_pa(patho_prefix_seq[pos : pos + 5])
    drifted_pa = -9.0 + 0.92 * ideal_pa
    for _ in range(9):
        patho_raw_samples.append(drifted_pa + rng.gauss(0.0, 0.35))

host_cls = gas.classify_raw_signal_prefix(host_raw_samples, host_sig_idx, min_seed_hits=4)
patho_cls = gas.classify_raw_signal_prefix(patho_raw_samples, host_sig_idx, min_seed_hits=4)

report(
    "nanopore_raw_signal_drift_invariant_classification",
    bool(host_cls["eject_host"]) is True
    and bool(patho_cls["eject_host"]) is False
    and int(host_cls["seed_hits"]) >= 15,
    f"host_hits={host_cls['seed_hits']}/{host_cls['total_seeds']} "
    f"pathogen_hits={patho_cls['seed_hits']}/{patho_cls['total_seeds']}",
)

# 6. ReadUntil 自适应采样实时延迟预算与 1% 稀缺病原体有效富集倍数对比核算
# 512 通道纳米孔阵列，穿孔速率 450 bp/s，分子均长 9000 bp（全长 20.0 s），宿主 99% vs 病原体 1%
ru_raw = gas.evaluate_read_until_enrichment(
    molecule_len_bp=9000.0,
    pore_speed_bps=450.0,
    target_fraction=0.01,
    decision_latency_s=0.40,
)
ru_slow_bc = gas.evaluate_read_until_enrichment(
    molecule_len_bp=9000.0,
    pore_speed_bps=450.0,
    target_fraction=0.01,
    decision_latency_s=4.50,
)
report(
    "read_until_realtime_enrichment_gain",
    abs(ru_raw["prefix_bp_before_eject"] - 180.0) < 1e-9
    and ru_raw["enrichment_factor"] > 11.5
    and ru_slow_bc["enrichment_factor"] < 3.6
    and ru_raw["enrichment_factor"] > 3.3 * ru_slow_bc["enrichment_factor"],
    f"raw_0.4s_enrich={ru_raw['enrichment_factor']:.2f}x "
    f"slow_bc_4.5s_enrich={ru_slow_bc['enrichment_factor']:.2f}x",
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
