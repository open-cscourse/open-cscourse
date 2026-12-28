"""验证 6.2.3 高效注意力与模型结构配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import efficient_arch as ea

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. MHA、GQA 与 MLA 的每词元全层键值缓存字节数精确核算（60 层，128 头，d_h=128，bf16）
b_mha = ea.kv_cache_bytes_per_token(60, 128, "mha", n_heads=128, elem_bytes=2)
b_gqa = ea.kv_cache_bytes_per_token(60, 128, "gqa", n_heads=128, n_kv_heads=8, elem_bytes=2)
b_mla = ea.kv_cache_bytes_per_token(60, 128, "mla", d_latent=512, d_rope=64, elem_bytes=2)
report(
    "kv_cache_budget",
    b_mha == 3932160 and b_gqa == 245760 and b_mla == 69120,
    f"MHA={b_mha}B GQA8={b_gqa}B MLA={b_mla}B ratio={b_mha / b_mla:.2f}x",
)

# 2. MLA 矩阵吸收潜空间直算与显式解压键向量得分的数值严格等价性
d_model, d_h, d_c, d_r, seq_len = 16, 8, 4, 2, 7
x_q = [((i * 7 + 3) % 11 - 5) * 0.2 for i in range(d_model)]
c_kv_seq = [[((t * 5 + c * 3) % 9 - 4) * 0.25 for c in range(d_c)] for t in range(seq_len)]
q_rope = [0.35, -0.45]
k_rope_seq = [[((t * 3 + p * 5) % 7 - 3) * 0.3 for p in range(d_r)] for t in range(seq_len)]
W_q = [[((m * 3 + r * 7) % 13 - 6) * 0.1 for r in range(d_h)] for m in range(d_model)]
W_uk = [[((c * 11 + r * 5) % 9 - 4) * 0.15 for r in range(d_h)] for c in range(d_c)]
s_abs = ea.mla_single_head_scores(x_q, c_kv_seq, q_rope, k_rope_seq, W_q, W_uk, absorb=True)
s_exp = ea.mla_single_head_scores(x_q, c_kv_seq, q_rope, k_rope_seq, W_q, W_uk, absorb=False)
err_mla = max(abs(u - v) for u, v in zip(s_abs, s_exp))
report("mla_matrix_absorption", err_mla < 1e-12, f"max_err={err_mla:.2e}")

# 3. 核化线性注意力左结合 O(N^2 d) 与右结合固定状态递推 O(N d^2) 的数值等价性
N_seq, d_k, d_v = 18, 6, 5
Q = [[((i * 5 + c * 3) % 11 - 5) * 0.25 for c in range(d_k)] for i in range(N_seq)]
K = [[((i * 7 + c * 2) % 13 - 6) * 0.20 for c in range(d_k)] for i in range(N_seq)]
V = [[((i * 3 + r * 5) % 9 - 4) * 0.30 for r in range(d_v)] for i in range(N_seq)]
out_quad = ea.causal_linear_attn_quadratic(Q, K, V)
out_rec = ea.causal_linear_attn_recurrent(Q, K, V)
err_lin = max(abs(u - v) for r1, r2 in zip(out_quad, out_rec) for u, v in zip(r1, r2))
report("linear_attention_associativity", err_lin < 1e-12, f"max_err={err_lin:.2e}")

# 4. 选择性状态空间（Mamba/S6）零阶保持离散化后串行递推与对数深度并行前缀扫描等价性
T_ssm = 19
x_seq = [((t * 7 + 1) % 11 - 5) * 0.3 for t in range(T_ssm)]
dt_seq = [0.05 + (t % 5) * 0.04 for t in range(T_ssm)]
b_seq = [((t * 3 + 2) % 9 - 4) * 0.2 for t in range(T_ssm)]
c_seq = [((t * 5 + 4) % 7 - 3) * 0.25 for t in range(T_ssm)]
pairs = ea.zoh_discretize_1d(x_seq, dt_seq, a_cont=-1.2, b_seq=b_seq)
lhs = ea.ssm_associative_op(ea.ssm_associative_op(pairs[0], pairs[1]), pairs[2])
rhs = ea.ssm_associative_op(pairs[0], ea.ssm_associative_op(pairs[1], pairs[2]))
assoc_err = max(abs(lhs[0] - rhs[0]), abs(lhs[1] - rhs[1]))
y_seq = ea.ssm_scan_sequential(pairs, c_seq)
y_par = ea.ssm_scan_parallel(pairs, c_seq)
err_ssm = max(abs(u - v) for u, v in zip(y_seq, y_par))
report(
    "selective_ssm_parallel_scan",
    assoc_err < 1e-12 and err_ssm < 1e-12,
    f"assoc_err={assoc_err:.2e} scan_err={err_ssm:.2e}",
)

# 5. 无辅助损失动态偏置 Top-K 混合专家路由（消除专家坍塌且保持无偏门控归一化）
n_experts, top_k, n_tokens = 8, 2, 64
# 构造倾向于前 2 号热门专家的偏斜亲和度分布
token_affs = []
for t in range(n_tokens):
    row = [0.55 if e < 2 else 0.30 for e in range(n_experts)]
    row[(t * 3) % n_experts] += 0.18
    row[(t * 5 + 1) % n_experts] += 0.12
    token_affs.append(row)

biases = [0.0] * n_experts
first_ratio = 0.0
last_ratio = 0.0
weight_sum_ok = True
for step in range(15):
    counts = [0] * n_experts
    for aff in token_affs:
        chosen, weights = ea.moe_route_bias_free(aff, biases, top_k)
        if abs(sum(weights) - 1.0) > 1e-9:
            weight_sum_ok = False
        for idx in chosen:
            counts[idx] += 1
    mean_cnt = (n_tokens * top_k) / n_experts
    ratio = max(counts) / mean_cnt
    if step == 0:
        first_ratio = ratio
    last_ratio = ratio
    biases = ea.update_expert_biases(biases, counts, gamma=0.03)

report(
    "moe_bias_free_load_balance",
    weight_sum_ok and first_ratio > 2.2 and last_ratio <= 1.25,
    f"imbalance_ratio {first_ratio:.2f} -> {last_ratio:.2f}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
