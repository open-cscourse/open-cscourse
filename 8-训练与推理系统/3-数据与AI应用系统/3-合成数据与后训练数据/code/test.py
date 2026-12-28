"""验证 8.3.3 合成数据与后训练数据配套代码与正文一致性 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import synthetic_posttrain as sp

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 无外部验证多代递归引发模型崩溃对比有验证加人类锚点混配
true_dist = [0.008, 0.015, 0.022, 0.165, 0.310, 0.235, 0.200, 0.025, 0.012, 0.008]
hist_collapse = sp.simulate_recursive_retraining(
    true_dist,
    num_generations=10,
    samples_per_gen=200,
    temperature=0.80,
    use_verifier=False,
    anchor_alpha=0.0,
    seed=2026,
)
hist_guarded = sp.simulate_recursive_retraining(
    true_dist,
    num_generations=10,
    samples_per_gen=200,
    temperature=0.80,
    use_verifier=True,
    k_candidates=4,
    anchor_alpha=0.25,
    seed=2026,
)
ent_0 = hist_collapse[0]["entropy"]
ent_col = hist_collapse[-1]["entropy"]
ent_grd = hist_guarded[-1]["entropy"]
tails_col = hist_collapse[-1]["surviving_tails"]
tails_grd = hist_guarded[-1]["surviving_tails"]
tv_col = hist_collapse[-1]["tv_distance"]
tv_grd = hist_guarded[-1]["tv_distance"]
report(
    "model_collapse_vs_anchored",
    tails_col == 0.0 and tails_grd == 6.0 and ent_col < 0.6 * ent_0 and tv_grd < 0.25 * tv_col,
    f"tails(collapse={int(tails_col)}, guarded={int(tails_grd)}) "
    f"H(0={ent_0:.2f}, col={ent_col:.2f}, grd={ent_grd:.2f}) "
    f"TV(col={tv_col:.3f}, grd={tv_grd:.3f})",
)

# 2. 拒绝采样 pass@k 无偏估计器数值精度与单调性校验
p_at_1 = sp.estimate_pass_at_k(n=20, c=4, k=1)
p_at_5 = sp.estimate_pass_at_k(n=20, c=4, k=5)
p_at_17 = sp.estimate_pass_at_k(n=20, c=4, k=17)
# 精确真值 1 - C(16, 5)/C(20, 5) = 1 - 4368/15504 = 11136/15504
exact_p5 = 1.0 - math.comb(16, 5) / math.comb(20, 5)
report(
    "unbiased_pass_at_k",
    abs(p_at_1 - 0.20) < 1e-12 and abs(p_at_5 - exact_p5) < 1e-12 and p_at_17 == 1.0,
    f"pass@1={p_at_1:.3f} pass@5={p_at_5:.4f} pass@17={p_at_17:.1f}",
)

# 3. 离线合成系统前缀键值缓存复用与 GPU/CPU 异构沙箱解耦成本核算
cost_opt = sp.account_synthesis_pipeline_cost(
    num_prompts=10000,
    k_samples=16,
    shared_prefix_tokens=2000,
    unique_prompt_tokens=250,
    gen_output_tokens=750,
    gpu_tokens_per_sec=8000.0,
    gpu_price_per_hour=2.40,
    cpu_verify_sec=0.50,
    cpu_core_price_per_hour=0.03,
    pass_rate=0.25,
    dedup_keep_rate=0.80,
    use_prefix_cache=True,
    decoupled_sandbox=True,
)
cost_naive = sp.account_synthesis_pipeline_cost(
    num_prompts=10000,
    k_samples=16,
    shared_prefix_tokens=2000,
    unique_prompt_tokens=250,
    gen_output_tokens=750,
    gpu_tokens_per_sec=8000.0,
    gpu_price_per_hour=2.40,
    cpu_verify_sec=0.50,
    cpu_core_price_per_hour=0.03,
    pass_rate=0.25,
    dedup_keep_rate=0.80,
    use_prefix_cache=False,
    decoupled_sandbox=False,
)
report(
    "disaggregated_pipeline_accounting",
    cost_opt["total_gpu_tokens"] == 1.8e8
    and cost_naive["total_gpu_tokens"] == 4.8e8
    and cost_opt["qualified_unique_samples"] == 32000.0
    and cost_opt["cost_per_qualified"] < 0.25 * cost_naive["cost_per_qualified"],
    f"opt_tokens={cost_opt['total_gpu_tokens']:.1e} "
    f"unit_cost(opt=${cost_opt['cost_per_qualified']:.5f}, naive=${cost_naive['cost_per_qualified']:.5f})",
)

# 4. MinHash 多样性去重拦截近似句式克隆并保留异构主题样本
raw_synth = [
    "To find the eigenvalues of matrix A, solve det(A - lambda I) = 0 step by step.",
    "To find the eigenvalues of matrix A, solve det(A - lambda I) = 0 step by step!",
    "Use binary search over a sorted array by halving the search interval each iteration.",
    "Configure Linux cgroups and seccomp filters to isolate untrusted sandbox containers.",
]
kept = sp.minhash_dedup_texts(raw_synth, jaccard_threshold=0.75, ngram=3, num_perm=32)
report(
    "minhash_diversity_dedup",
    kept == [0, 2, 3],
    f"kept_indices={kept}",
)

# 5. 成对偏好标注 Cohen's Kappa 一致性与长度偏见分层配平去偏
r1 = [1, 1, 0, 1, 0, 0, 1, 0, 1, 0]
r2 = [1, 1, 0, 1, 0, 1, 1, 0, 1, 0]  # 9/10 一致
kappa_high = sp.cohens_kappa(r1, r2)
r_noise = [0, 1, 1, 0, 1, 0, 0, 1, 0, 1]
kappa_low = sp.cohens_kappa(r1, r_noise)

biased_pairs = [
    {"prompt": "q1", "chosen": "A" * 420, "rejected": "B" * 80},   # 严重冗长偏见，应被筛除
    {"prompt": "q2", "chosen": "A" * 210, "rejected": "B" * 190},  # +20
    {"prompt": "q3", "chosen": "A" * 185, "rejected": "B" * 205},  # -20
    {"prompt": "q4", "chosen": "A" * 240, "rejected": "B" * 230},  # +10
    {"prompt": "q5", "chosen": "A" * 220, "rejected": "B" * 232},  # -12
]
balanced = sp.filter_length_balanced_pairs(biased_pairs, max_rel_diff=0.20, max_mean_diff_chars=12.0)
mean_gap = abs(sum(len(p["chosen"]) - len(p["rejected"]) for p in balanced)) / len(balanced)
report(
    "preference_kappa_and_length_debias",
    kappa_high > 0.75 and kappa_low < 0.1 and len(balanced) == 4 and mean_gap <= 2.0,
    f"kappa_high={kappa_high:.3f} balanced_n={len(balanced)} mean_len_gap={mean_gap:.2f}",
)

# 6. RLVR 反奖励黑客与最近发展区难度窗口筛题及数据血缘去污核查
cand_problems = [
    {"id": "mc_guess", "kind": "math", "is_multiple_choice": True, "k_rollouts": 16, "c_pass": 8},
    {"id": "weak_code", "kind": "code", "num_tests": 1, "k_rollouts": 16, "c_pass": 6},
    {"id": "trivial", "kind": "math", "k_rollouts": 16, "c_pass": 16},
    {"id": "impossible", "kind": "math", "k_rollouts": 16, "c_pass": 0},
    {"id": "zpd_mid", "kind": "code", "num_tests": 8, "k_rollouts": 16, "c_pass": 8},
    {"id": "zpd_hard", "kind": "math", "k_rollouts": 16, "c_pass": 4},
]
zpd = sp.filter_rlvr_prompts_by_difficulty(cand_problems, p_min=0.125, p_max=0.875, min_unit_tests=3)

bench_ngram = {"prove that for every prime p greater than three p squared minus one"}
rec_clean = sp.build_provenance_record(
    sample_id="s1",
    source_uri="hf://open-corpus/doc42",
    source_license="Apache-2.0",
    generator_model="Qwen-72B-Instruct",
    prompt_template="Rewrite textbook passage with step-by-step derivation",
    sample_text="Compute modular inverse using extended Euclidean algorithm in log steps",
    verifier_id="sandbox-pytest-v2",
    allowed_licenses={"Apache-2.0", "MIT", "CC-BY-4.0"},
    eval_benchmark_ngrams=bench_ngram,
)
rec_leaked = sp.build_provenance_record(
    sample_id="s2",
    source_uri="hf://open-corpus/doc99",
    source_license="Apache-2.0",
    generator_model="Qwen-72B-Instruct",
    prompt_template="Rewrite textbook passage with step-by-step derivation",
    sample_text="Task prove that for every prime p greater than three p squared minus one is divisible by 24",
    verifier_id="sandbox-pytest-v2",
    allowed_licenses={"Apache-2.0", "MIT", "CC-BY-4.0"},
    eval_benchmark_ngrams=bench_ngram,
)
report(
    "rlvr_zpd_and_provenance",
    [item["id"] for item in zpd] == ["zpd_mid", "zpd_hard"]
    and rec_clean["admitted"]
    and (not rec_leaked["admitted"])
    and rec_leaked["contaminated"],
    f"zpd_ids={[item['id'] for item in zpd]} clean={rec_clean['admitted']} leaked_blocked={rec_leaked['contaminated']}",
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
