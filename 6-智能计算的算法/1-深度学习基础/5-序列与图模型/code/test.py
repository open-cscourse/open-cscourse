"""验证 6.1.5 序列与图模型配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import seq_graph_ops as sg

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 30 步时间跨度下普通 Elman RNN 梯度消失/爆炸与带遗忘门加性记忆单元梯度保持对比
T = 30
xs_small = [1e-5 * ((-1) ** t) for t in range(T)]
w_xh = [0.4, -0.3, 0.25]
W_shrink = [[0.50, 0.05, 0.0], [-0.05, 0.48, 0.02], [0.0, -0.02, 0.45]]
W_explode = [[1.32, 0.08, 0.0], [-0.08, 1.30, 0.04], [0.0, -0.04, 1.28]]

_, ratio_vanish = sg.rnn_vs_gated_bptt_norm(xs_small, W_shrink, w_xh, forget_gate=None)
_, ratio_explode = sg.rnn_vs_gated_bptt_norm(xs_small, W_explode, w_xh, forget_gate=None)
_, ratio_gated = sg.rnn_vs_gated_bptt_norm(xs_small, W_shrink, w_xh, forget_gate=0.98)
report(
    "bptt_30step_decay_vs_gated",
    ratio_vanish < 1e-8 and ratio_explode > 1e3 and abs(ratio_gated - (0.98 ** 29)) < 1e-12,
    f"vanish={ratio_vanish:.2e} explode={ratio_explode:.2e} gated={ratio_gated:.4f}",
)

# 2. 解析 BPTT 首步梯度与中心有限差分数值梯度核对 + 全局梯度范数裁剪方向保持验证
xs_short = [0.4, -0.25, 0.5, 0.3, -0.15, 0.35]
norm_ana, _ = sg.rnn_vs_gated_bptt_norm(xs_short, W_shrink, w_xh, forget_gate=None)
# 独立通过扰动 h_1 各分量验证解析 BPTT 梯度精确性
dim = len(w_xh)
h1 = [math.tanh(w_xh[i] * xs_short[0]) for i in range(dim)]


def forward_from_h1(h_init):
    h = list(h_init)
    for x_t in xs_short[1:]:
        h = [math.tanh(sum(W_shrink[i][j] * h[j] for j in range(dim)) + w_xh[i] * x_t) for i in range(dim)]
    return 0.5 * sum(v * v for v in h)


eps = 1e-6
num_grad = []
for k in range(dim):
    hp, hm = list(h1), list(h1)
    hp[k] += eps
    hm[k] -= eps
    num_grad.append((forward_from_h1(hp) - forward_from_h1(hm)) / (2.0 * eps))
norm_num = math.sqrt(sum(g * g for g in num_grad))
raw_g = [30.0, -40.0, 120.0]  # 原始二范数 = 130.0
clipped_g, orig_norm = sg.clip_grad_l2_norm(raw_g, max_norm=5.0)
clipped_norm = math.sqrt(sum(g * g for g in clipped_g))
cos_sim = sum(a * b for a, b in zip(raw_g, clipped_g)) / (orig_norm * clipped_norm)
report(
    "bptt_gradcheck_and_clipping",
    abs(norm_ana - norm_num) < 1e-9 and abs(clipped_norm - 5.0) < 1e-9 and abs(cos_sim - 1.0) < 1e-12,
    f"grad_err={abs(norm_ana - norm_num):.2e} clipped_norm={clipped_norm:.4f} cos={cos_sim:.6f}",
)

# 3. 软对齐点积注意力（Luong Attention）概率归一性与高相关源位置动态聚焦验证
enc_states = [
    [1.0, 0.0, -0.5, 0.2],
    [-0.2, 2.4, 0.1, 0.8],
    [0.3, -0.4, 1.8, -0.1],
    [0.1, 0.2, -0.3, 1.5],
]
dec_query = [-0.1, 2.2, 0.05, 0.7]  # 与第 1 号源状态高度对齐
ctx, attn_w = sg.luong_dot_attention(dec_query, enc_states)
report(
    "soft_alignment_attention",
    abs(sum(attn_w) - 1.0) < 1e-12 and attn_w[1] > 0.85 and len(ctx) == 4,
    f"sum_w={sum(attn_w):.6f} peak_w1={attn_w[1]:.4f}",
)

# 4. 对称归一化 GCN 层的严格节点置换等变性 F(P X, P A P^T) == P F(X, A) 验证
adj = [
    [0.0, 1.0, 1.0, 0.0, 0.0],
    [1.0, 0.0, 1.0, 1.0, 0.0],
    [1.0, 1.0, 0.0, 0.0, 1.0],
    [0.0, 1.0, 0.0, 0.0, 1.0],
    [0.0, 0.0, 1.0, 1.0, 0.0],
]
feats = [
    [1.2, -0.5, 0.3],
    [-0.4, 0.9, 1.1],
    [0.7, 0.2, -0.8],
    [-1.1, 0.4, 0.6],
    [0.5, -0.7, 0.9],
]
W_gcn = [[0.6, -0.3], [0.4, 0.8], [-0.5, 0.7]]
out_orig = sg.gcn_layer_forward(adj, feats, W_gcn, use_relu=True)

perm = [3, 0, 4, 1, 2]  # 新编号 i 对应原节点 perm[i]
adj_perm = [[adj[perm[i]][perm[j]] for j in range(5)] for i in range(5)]
feats_perm = [feats[perm[i]] for i in range(5)]
out_perm = sg.gcn_layer_forward(adj_perm, feats_perm, W_gcn, use_relu=True)
out_orig_permuted = [out_orig[perm[i]] for i in range(5)]
max_equiv_err = max(
    abs(out_perm[i][c] - out_orig_permuted[i][c]) for i in range(5) for c in range(2)
)
report("gcn_permutation_equivariance", max_equiv_err < 1e-12, f"max_err={max_equiv_err:.2e}")

# 5. 多层堆叠图卷积传播引发节点表示过平滑（节点间特征离散方差单调塌缩）定量验证
eye3 = [[1.0 if r == c else 0.0 for c in range(3)] for r in range(3)]
h_cur = [list(row) for row in feats]
var_0 = sg.node_feature_variance(h_cur)
for _ in range(4):
    h_cur = sg.gcn_layer_forward(adj, h_cur, eye3, use_relu=False)
var_4 = sg.node_feature_variance(h_cur)
for _ in range(16):
    h_cur = sg.gcn_layer_forward(adj, h_cur, eye3, use_relu=False)
var_20 = sg.node_feature_variance(h_cur)
report(
    "gcn_oversmoothing_decay",
    var_0 > var_4 > var_20 and var_20 / var_0 < 1e-3,
    f"var0={var_0:.4f} var4={var_4:.4e} var20={var_20:.4e}",
)

# 6. 高基数稀疏类别特征嵌入表查找与双塔协同过滤内积推荐打分验证
emb_tables = {
    "user_id": [[0.8, 0.1, -0.2], [-0.3, 0.9, 0.4], [0.2, -0.5, 0.7]],
    "user_city": [[0.2, 0.0, 0.1], [0.0, 0.3, -0.1]],
    "item_id": [[0.9, 0.2, -0.1], [-0.4, 0.8, 0.5], [0.1, -0.6, 0.8]],
    "item_tag": [[0.3, 0.1, 0.0], [-0.1, 0.4, 0.2]],
}
W_u = [[1.0, 0.2], [0.1, 1.0], [-0.2, 0.3]]
W_i = [[1.0, 0.1], [0.2, 1.0], [-0.1, 0.4]]
score_match, eu, ei_pos = sg.two_tower_recommend_score(
    emb_tables, [("user_id", 0), ("user_city", 0)], [("item_id", 0), ("item_tag", 0)], W_u, W_i
)
score_mismatch, _, ei_neg = sg.two_tower_recommend_score(
    emb_tables, [("user_id", 0), ("user_city", 0)], [("item_id", 2), ("item_tag", 1)], W_u, W_i
)
report(
    "sparse_embedding_two_tower",
    score_match > score_mismatch and len(eu) == 2 and len(ei_pos) == 2,
    f"match={score_match:.4f} mismatch={score_mismatch:.4f}",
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
