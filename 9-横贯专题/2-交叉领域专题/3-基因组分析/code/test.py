"""验证 9.2.3 基因组分析配套代码功能与正文逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import genome_analysis_sim as gas

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 滑动窗口 (w=6, k=7)-Minimizer 草图提取索引压缩与局部突变后共享种子检验
ref_demo = (
    "ACGTACGTGCTAGCTAGCATCGATCGATGCTAGCTAGCGATCGATCGTAGCTAGCTAGCATCG"
    "TACGATCGATGCTAGCATCGATCGATGCTAGCTAGCATCGATCGTAGCTAGCATCGATCGATG"
    "GCTAGCTAGCATCGATCGATGCTAGCTAGCGATCGATCGTAGCTAGCTAGCATCGTACGATCG"
)
all_kmer_count = len(ref_demo) - 7 + 1
ref_mins = gas.extract_minimizers(ref_demo, k=7, w=6)
donor_seg = ref_demo[40:105]
# 在第 32 位引入 1 处单碱基变异，验证两端窗口 Minimizer 代表元依然保持共享命中
mutated_read = donor_seg[:32] + ("A" if donor_seg[32] != "A" else "G") + donor_seg[33:]
read_mins = gas.extract_minimizers(mutated_read, k=7, w=6)
ref_min_set = {km for km, _ in ref_mins}
shared_mins = [km for km, _ in read_mins if km in ref_min_set]
compression_ratio = all_kmer_count / len(ref_mins)
report(
    "minimizer_sketch_compression_and_shared_seed",
    compression_ratio > 2.5 and len(shared_mins) >= 6,
    f"all_kmers={all_kmer_count} minimizers={len(ref_mins)} "
    f"compression={compression_ratio:.2f}x shared_hits={len(shared_mins)}",
)

# 2. BWT 与 FM-Index 反向精确匹配（与暴力扫描全位置集合完全一致）
fm_idx = gas.build_fm_index(ref_demo)
queries = ["GCTAGCT", "ATCGATC", "TACGATC", "GGGGGGG", "ACGTACG"]
exact_match_ok = True
for q in queries:
    expected = [i for i in range(len(ref_demo) - len(q) + 1) if ref_demo[i : i + len(q)] == q]
    got = gas.fm_backward_search(fm_idx, q)
    if got != expected:
        exact_match_ok = False
report(
    "fm_index_backward_search_exact",
    exact_match_ok and len(gas.fm_backward_search(fm_idx, "GCTAGCT")) >= 3,
    f"bwt_len={fm_idx['length']} hits_GCTAGCT={gas.fm_backward_search(fm_idx, 'GCTAGCT')}",
)

# 3. 鸽巢原理 (e + 1) 分段预过滤器零假阴性（Zero False Negatives）与筛除率检验
# 构造一条较长参考基因组（长 600 bp），植入多组含 e <= 2 处替换/插入/缺失的 36 bp 读段
blocks = ["ACGTTGCA", "GCTAGCTA", "CATCGATC", "TAGCGATC", "CGATCGTA", "GTACGTAC"]
long_ref = "".join(blocks[(i * 7 + 3) % len(blocks)] for i in range(75))  # 600 bp
long_fm = gas.build_fm_index(long_ref)

true_origins = [48, 176, 312, 440]
test_reads = [
    # 2 处碱基替换
    long_ref[48:58] + "T" + long_ref[59:73] + "A" + long_ref[74:84],
    # 1 处单碱基插入 + 1 处替换（保持 36 bp）
    long_ref[176:188] + "G" + long_ref[188:202] + "C" + long_ref[203:211],
    # 1 处单碱基缺失 + 1 处替换（补齐 36 bp）
    long_ref[312:322] + long_ref[323:338] + "T" + long_ref[339:349],
    # 零错误精确读段
    long_ref[440:476],
]
zero_fn = True
total_cands = 0
max_e = 2
for origin, rd in zip(true_origins, test_reads):
    win = long_ref[max(0, origin - max_e) : min(len(long_ref), origin + len(rd) + max_e)]
    ed = gas.semiglobal_edit_distance(win, rd)
    cands = gas.pigeonhole_filter_candidates(long_ref, long_fm, rd, max_edits=max_e)
    total_cands += len(cands)
    if ed > max_e or not any(abs(c - origin) <= max_e for c in cands):
        zero_fn = False

total_positions = len(test_reads) * (len(long_ref) - 36 + 1)
pruned_ratio = 1.0 - (total_cands / total_positions)
report(
    "pigeonhole_filter_zero_false_negatives",
    zero_fn and pruned_ratio > 0.90,
    f"zero_false_negatives={zero_fn} total_cands={total_cands}/{total_positions} "
    f"pruned={pruned_ratio*100:.1f}%",
)

# 4. 带状 Gotoh 三状态仿射空位动态规划（成段连续空位优于零散空位，且填表单元大幅削减）
ref_win = "ACGTACGTGCTAGCTAGCATCGATCGATGCTAGCTAGCGATCGATCGTAGCTAGCTAGCA"  # 60 bp
# 在第 24 位缺失连续 4 bp，仿射罚分 -6 - 4*1 = -10，56 个匹配碱基得分 56*2 = 112，理论总分 102
read_del4 = ref_win[:24] + ref_win[28:]  # 56 bp
banded_res = gas.banded_affine_align(ref_win, read_del4, band_width=5)
full_res = gas.banded_affine_align(ref_win, read_del4, band_width=65)
cell_reduction = full_res["full_cells"] / banded_res["cells_computed"]
report(
    "banded_gotoh_affine_gap_dp",
    banded_res["best_score"] == 102
    and banded_res["best_score"] == full_res["best_score"]
    and cell_reduction > 5.0,
    f"score={banded_res['best_score']} banded_cells={banded_res['cells_computed']} "
    f"full_cells={full_res['full_cells']} speedup_cells={cell_reduction:.2f}x",
)

# 5. Phred 质量分数贝叶斯二倍体变异检测（区分低质量测序噪声与高质量杂合单核苷酸变异）
# 场景一：10x 堆叠含 8 个 Q30 的 A 与 2 个低质量 Q10 的 C（测序噪声，应判为纯合参考 AA）
noisy_bases = ["A"] * 8 + ["C"] * 2
noisy_quals = [30] * 8 + [10] * 2
call_noise = gas.call_diploid_genotype(noisy_bases, noisy_quals, ref_base="A", alt_base="C")

# 场景二：20x 堆叠含 10 个 Q30 的 A 与 10 个 Q30 的 C（真实杂合变异，应高置信度判为 AC）
het_bases = ["A"] * 10 + ["C"] * 10
het_quals = [30] * 20
call_het = gas.call_diploid_genotype(het_bases, het_quals, ref_base="A", alt_base="C")
report(
    "phred_bayesian_diploid_variant_calling",
    call_noise["best_genotype"] == "AA"
    and float(call_noise["posteriors"]["AA"]) > 0.99  # type: ignore[index]
    and call_het["best_genotype"] == "AC"
    and float(call_het["posteriors"]["AC"]) > 0.999999  # type: ignore[index]
    and float(call_het["qual_phred"]) > 150.0,
    f"noise_gt={call_noise['best_genotype']}(P={call_noise['posteriors']['AA']:.4f}) "  # type: ignore[index]
    f"het_gt={call_het['best_genotype']}(QUAL={call_het['qual_phred']:.1f})",
)

# 6. 泛基因组有向无环变异图（Variation Graph）消除单一线性参考偏见
# 节点 0 (左翼 10bp) -> 节点 1 (参考直接跨越或短路径) / 节点 2 (人群多态 8bp 插入片段) -> 节点 3 (右翼 10bp)
vg_nodes = ["ACGTGCTAGC", "A", "ATTGCCGA", "ATCGATCGAT"]
vg_edges = {0: [1, 2], 1: [3], 2: [3], 3: []}
# 单一线性参考仅包含路径 0 -> 1 -> 3
linear_nodes = ["ACGTGCTAGC" + "A" + "ATCGATCGAT"]
linear_edges = {0: []}
# 受试者携带多态插入分支 0 -> 2 -> 3 的 28 bp 读段
donor_read = "ACGTGCTAGC" + "ATTGCCGA" + "ATCGATCGAT"

lin_align = gas.align_to_variation_graph(linear_nodes, linear_edges, donor_read)
vg_align = gas.align_to_variation_graph(vg_nodes, vg_edges, donor_read)
report(
    "pangenome_variation_graph_vs_linear_bias",
    vg_align["best_score"] == len(donor_read) * 2
    and vg_align["best_score"] - lin_align["best_score"] >= 20,
    f"linear_score={lin_align['best_score']} pangenome_dag_score={vg_align['best_score']}",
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
