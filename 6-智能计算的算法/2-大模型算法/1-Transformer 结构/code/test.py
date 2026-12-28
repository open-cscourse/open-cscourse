"""验证 6.2.1 Transformer 结构配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import transformer_core as tc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 因果掩码多头自注意力未来词元零泄漏校验（篡改未来位置输入完全不影响前缀输出）
T, D, H = 4, 8, 2
X1 = [[((t * 7 + c * 3) % 11 - 5) * 0.2 for c in range(D)] for t in range(T)]
X2 = [row[:] for row in X1]
X2[3] = [99.0] * D  # 剧烈篡改第 3 号未来词元
Wq = [[((r * 5 + c * 2) % 9 - 4) * 0.1 for c in range(D)] for r in range(D)]
Wk = [[((r * 3 + c * 7) % 9 - 4) * 0.1 for c in range(D)] for r in range(D)]
Wv = [[((r * 2 + c * 5) % 9 - 4) * 0.1 for c in range(D)] for r in range(D)]
Wo = [[((r * 11 + c * 3) % 9 - 4) * 0.1 for c in range(D)] for r in range(D)]
out_c1 = tc.multi_head_self_attention(X1, Wq, Wk, Wv, Wo, H, causal=True)
out_c2 = tc.multi_head_self_attention(X2, Wq, Wk, Wv, Wo, H, causal=True)
out_bi1 = tc.multi_head_self_attention(X1, Wq, Wk, Wv, Wo, H, causal=False)
out_bi2 = tc.multi_head_self_attention(X2, Wq, Wk, Wv, Wo, H, causal=False)
prefix_diff_causal = max(abs(out_c1[t][c] - out_c2[t][c]) for t in range(3) for c in range(D))
prefix_diff_bi = max(abs(out_bi1[t][c] - out_bi2[t][c]) for t in range(3) for c in range(D))
report(
    "causal_mha_no_leakage",
    prefix_diff_causal < 1e-12 and prefix_diff_bi > 0.1,
    f"causal_diff={prefix_diff_causal:.2e} bidir_diff={prefix_diff_bi:.3f}",
)

# 2. 高维点积未除以 sqrt(d_k) 引发 Softmax 概率饱和与梯度坍缩定量验证 (d_k = 256)
import random
rng = random.Random(42)
dk_high = 256
q_hi = [1.0 if rng.random() < 0.5 else -1.0 for _ in range(dk_high)]
keys_hi = [[1.0 if rng.random() < 0.5 else -1.0 for _ in range(dk_high)] for _ in range(16)]
unscaled_stat = tc.dot_product_saturation_probe(q_hi, keys_hi, scale=False)
scaled_stat = tc.dot_product_saturation_probe(q_hi, keys_hi, scale=True)
report(
    "sqrt_dk_prevents_saturation",
    unscaled_stat["max_prob"] > 0.99999
    and unscaled_stat["peak_grad_factor"] < 1e-5
    and scaled_stat["peak_grad_factor"] > 0.05,
    f"unscaled_grad={unscaled_stat['peak_grad_factor']:.2e} scaled_grad={scaled_stat['peak_grad_factor']:.3f}",
)

# 3. Pre-Norm (RMSNorm + SwiGLU) 前向数值与单层 12 * d_model^2 参数量账本校验
d_m = 768
budget = tc.decoder_layer_param_count(d_m)
normed = tc.rmsnorm([3.0, 4.0, -3.0, -4.0], [1.0, 1.0, 1.0, 1.0], eps=0.0)
rms_val = math.sqrt(sum(v * v for v in normed) / len(normed))
ffn_out = tc.swiglu_ffn([[1.0, -0.5]], [[0.4, -0.2, 0.3], [0.1, 0.5, -0.4]],
                        [[0.2, 0.3, -0.1], [-0.3, 0.2, 0.4]], [[0.5, -0.1], [0.2, 0.3], [-0.4, 0.2]])
report(
    "rmsnorm_swiglu_and_12d2_budget",
    budget["linear_total"] == 12 * d_m * d_m and abs(rms_val - 1.0) < 1e-12 and len(ffn_out[0]) == 2,
    f"linear_params={budget['linear_total']} expected={12 * d_m * d_m} rms={rms_val:.4f}",
)

# 4. 旋转位置编码 RoPE 相对位置内积严格不变性 <R_m q, R_n k> == <R_{m-n} q, k> 与 NTK 基底扩展
q_vec = [0.7, -1.2, 0.4, 0.9, -0.5, 1.1, 0.3, -0.8]
k_vec = [-0.6, 0.8, 1.3, -0.4, 0.9, 0.2, -1.0, 0.5]
m_pos, n_pos = 137, 59
rq = tc.apply_rope(q_vec, m_pos)
rk = tc.apply_rope(k_vec, n_pos)
dot_abs = sum(a * b for a, b in zip(rq, rk))
rq_rel = tc.apply_rope(q_vec, m_pos - n_pos)
dot_rel = sum(a * b for a, b in zip(rq_rel, k_vec))
norm_q_orig = sum(v * v for v in q_vec)
norm_q_rot = sum(v * v for v in rq)
ntk_b = tc.ntk_scaled_base(10000.0, 8, scale_factor=4.0)
report(
    "rope_relative_invariance_and_ntk",
    abs(dot_abs - dot_rel) < 1e-12 and abs(norm_q_orig - norm_q_rot) < 1e-12 and ntk_b > 10000.0,
    f"dot_err={abs(dot_abs - dot_rel):.2e} norm_err={abs(norm_q_orig - norm_q_rot):.2e} ntk_base={ntk_b:.1f}",
)

# 5. 字节对编码 BPE 迭代词表合并压缩与无损解码还原验证
corpus = {"low": 5, "lower": 2, "newest": 6, "widest": 3}
merges = tc.train_bpe(corpus, num_merges=8)
enc_newest = tc.bpe_encode_word("newest", merges)
enc_lower = tc.bpe_encode_word("lower", merges)
decoded = tc.bpe_decode_tokens(enc_newest + enc_lower)
report(
    "bpe_merge_and_lossless_decode",
    len(enc_newest) < len("newest") + 1 and decoded == "newest lower",
    f"merges={len(merges)} newest_tokens={enc_newest} decoded='{decoded}'",
)

# 6. 困惑度计算与温度缩放加 Top-p 核采样截断重归一化校验
ppl_res = tc.perplexity_from_logprobs([math.log(0.5), math.log(0.25), math.log(0.5)])
# 几何平均概率为 (1/16)^(1/3)，倒数困惑度应为 16^(1/3)
expected_ppl = 16.0 ** (1.0 / 3.0)
sample_logits = [4.0, 3.2, 2.5, -1.0, -3.0]
chosen_idx, dist = tc.sample_top_p(sample_logits, temperature=0.8, top_k=4, top_p=0.85, u=0.6)
greedy_idx, _ = tc.sample_top_p(sample_logits, temperature=0.0)
report(
    "perplexity_and_top_p_sampling",
    abs(ppl_res["ppl"] - expected_ppl) < 1e-12
    and len(dist) == 2
    and abs(sum(dist.values()) - 1.0) < 1e-12
    and greedy_idx == 0,
    f"ppl={ppl_res['ppl']:.4f} kept_tokens={len(dist)} chosen={chosen_idx}",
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
