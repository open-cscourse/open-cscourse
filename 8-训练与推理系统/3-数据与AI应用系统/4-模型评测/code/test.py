"""验证 8.3.4 模型评测配套代码与正文一致性 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import model_eval as me

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 跨不同分词器词表压缩率的困惑度 PPL 假象与每字节比特数 BPB 归一化验证
# 同一份 400,000 UTF-8 字节语料，32k 词表模型切出 125,000 词元，128k 词表模型切出 100,000 词元
res_32k = me.compute_bpb_and_ppl(total_nll_nats=237500.0, num_tokens=125000, num_utf8_bytes=400000)
res_128k = me.compute_bpb_and_ppl(total_nll_nats=215000.0, num_tokens=100000, num_utf8_bytes=400000)
report(
    "cross_tokenizer_bpb_vs_ppl",
    res_128k["ppl"] > res_32k["ppl"]
    and res_128k["bpb"] < res_32k["bpb"]
    and abs(res_32k["bpb"] - 0.8566) < 1e-3
    and abs(res_128k["bpb"] - 0.7755) < 1e-3,
    f"32k(PPL={res_32k['ppl']:.2f}, BPB={res_32k['bpb']:.4f}) "
    f"128k(PPL={res_128k['ppl']:.2f}, BPB={res_128k['bpb']:.4f})",
)

# 2. 代码与数学任务无偏 pass@k 组合估计器数值精度测试
p1 = me.estimate_pass_at_k(n=20, c=4, k=1)
p5 = me.estimate_pass_at_k(n=20, c=4, k=5)
exact_p5 = 1.0 - math.comb(16, 5) / math.comb(20, 5)
report(
    "unbiased_pass_at_k",
    abs(p1 - 0.20) < 1e-12 and abs(p5 - exact_p5) < 1e-12 and me.estimate_pass_at_k(16, 3, 14) == 1.0,
    f"pass@1={p1:.3f} pass@5={p5:.4f}",
)

# 3. 配对麦克尼马尔检验削减共性题目方差与簇级自助法置信区间测试
# 2500 道题中同对 1860 题、同错 580 题，分歧题 A 胜 15 题、B 胜 45 题（总分 75.0% vs 76.2%）
out_a = [1] * 1860 + [1] * 15 + [0] * 45 + [0] * 580
out_b = [1] * 1860 + [0] * 15 + [1] * 45 + [0] * 580
mcn = me.paired_mcnemar_test(out_a, out_b)

# 簇级自助法检验同一题目高相关多次采样（每题全对或全错）的标准误远大于独立词元假设
correlated_clusters = [[1] * 8] * 150 + [[0] * 8] * 50
boot = me.clustered_bootstrap_ci(correlated_clusters, num_boot=2000, seed=42)
naive_independent_se = math.sqrt(0.75 * 0.25 / (200 * 8))
report(
    "paired_mcnemar_and_cluster_bootstrap",
    abs(mcn["diff"] - 0.012) < 1e-9
    and mcn["se_paired"] < 0.30 * mcn["se_independent"]
    and mcn["p_value"] < 0.001
    and boot["se_cluster"] > 2.2 * naive_independent_se,
    f"diff={mcn['diff']*100:.2f}% SE_ind={mcn['se_independent']*100:.2f}% "
    f"SE_pair={mcn['se_paired']*100:.2f}% p={mcn['p_value']:.5f} "
    f"SE_cluster={boot['se_cluster']:.4f}",
)

# 4. 自动裁判双向位置交换与长度回归控制（LC-WinRate）消除位置及冗长偏见
# 构造模型 A 实质质量略逊于 B（等长真实胜率约 40%），但占位置 1 优势且平均多堆砌冗长词元
duels = (
    [{"fwd_a_score": 1.0, "rev_a_score": 0.0, "len_diff": 120.0}] * 30
    + [{"fwd_a_score": 1.0, "rev_a_score": 1.0, "len_diff": 220.0}] * 42
    + [{"fwd_a_score": 0.0, "rev_a_score": 0.0, "len_diff": 160.0}] * 12
    + [{"fwd_a_score": 1.0, "rev_a_score": 1.0, "len_diff": -10.0}] * 14
    + [{"fwd_a_score": 0.0, "rev_a_score": 0.0, "len_diff": -20.0}] * 22
)
deb = me.debias_judge_win_rate(duels, len_scale=100.0)
report(
    "judge_position_and_length_debias",
    deb["raw_fwd_win_rate"] > 0.70
    and 0.55 < deb["position_swapped_win_rate"] < 0.62
    and 0.25 < deb["lc_win_rate"] < 0.45
    and deb["length_slope"] > 0.4,
    f"raw_fwd={deb['raw_fwd_win_rate']:.3f} swapped={deb['position_swapped_win_rate']:.3f} "
    f"lc_win={deb['lc_win_rate']:.3f} slope={deb['length_slope']:.2f}",
)

# 5. 布拉德利-特里（Bradley-Terry）极大似然等级分对比赛输入顺序严格不变（对比在线增量 Elo 顺序敏感）
arena_logs = (
    [("Model_Top", "Model_Mid", 1.0)] * 28
    + [("Model_Top", "Model_Mid", 0.0)] * 12
    + [("Model_Mid", "Model_Base", 1.0)] * 30
    + [("Model_Mid", "Model_Base", 0.0)] * 10
    + [("Model_Top", "Model_Base", 1.0)] * 36
    + [("Model_Top", "Model_Base", 0.0)] * 4
)
bt_fwd = me.fit_bradley_terry_elo(arena_logs)
bt_rev = me.fit_bradley_terry_elo(list(reversed(arena_logs)))
elo_online_fwd = me.incremental_online_elo(arena_logs)
elo_online_rev = me.incremental_online_elo(list(reversed(arena_logs)))

max_bt_diff = max(abs(bt_fwd[k] - bt_rev[k]) for k in bt_fwd)
max_online_diff = max(abs(elo_online_fwd[k] - elo_online_rev[k]) for k in elo_online_fwd)
report(
    "bradley_terry_order_invariance",
    bt_fwd["Model_Top"] > bt_fwd["Model_Mid"] > bt_fwd["Model_Base"]
    and max_bt_diff < 1e-6
    and max_online_diff > 15.0,
    f"BT_Top={bt_fwd['Model_Top']:.1f} BT_order_diff={max_bt_diff:.2e} "
    f"OnlineElo_order_diff={max_online_diff:.1f}",
)

# 6. 线上查询分布群体稳定性指数（PSI）漂移检测与高漂移分桶定位
base_dist = [0.35, 0.25, 0.20, 0.15, 0.05]
stable_counts = [3420, 2550, 1980, 1520, 530]
shifted_counts = [2200, 1800, 2100, 1900, 2000]  # 第 5 号多跳合规分桶由 5% 升至 20%
res_stable = me.compute_psi_drift(base_dist, stable_counts)
res_shift = me.compute_psi_drift(base_dist, shifted_counts)
report(
    "online_psi_drift_detection",
    res_stable["status"] == "stable"
    and res_stable["psi"] < 0.01
    and res_shift["status"] == "critical"
    and abs(res_shift["psi"] - 0.3013) < 1e-3
    and res_shift["top_drift_bucket"] == 4,
    f"stable_psi={res_stable['psi']:.4f} shift_psi={res_shift['psi']:.4f} "
    f"status={res_shift['status']} top_bucket={res_shift['top_drift_bucket']}",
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
