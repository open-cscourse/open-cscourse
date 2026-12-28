"""验证 6.2.6 多模态模型配套代码功能与正文逐字一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import multimodal as mm

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. ViT 图像分块展平与 PixelUnshuffle 2x2 像素重排 4 倍无损词元压缩核验（32x32x3, P=8）
H, W, C, P = 32, 32, 3, 8
img = [
    [[float(r * 100 + c * 3 + ch) for ch in range(C)] for c in range(W)]
    for r in range(H)
]
vit_toks, vlm_toks = mm.vit_patchify_and_unshuffle(img, patch_size=P, merge_factor=2)
total_vals_orig = sum(v for row in img for pix in row for v in pix)
total_vals_merged = sum(v for tok in vlm_toks for v in tok)
report(
    "vit_patchify_and_unshuffle",
    len(vit_toks) == 16
    and len(vit_toks[0]) == P * P * C
    and len(vlm_toks) == 4
    and len(vlm_toks[0]) == 4 * P * P * C
    and abs(total_vals_orig - total_vals_merged) < 1e-9,
    f"vit={len(vit_toks)}x{len(vit_toks[0])} merged={len(vlm_toks)}x{len(vlm_toks[0])}",
)

# 2. CLIP 双塔对称 InfoNCE 对比损失在对角正样本对齐 vs 错位排列下的单调性核验
anchors = [
    [1.0, 0.0, 0.0, 0.0],
    [0.0, 1.0, 0.0, 0.0],
    [0.0, 0.0, 1.0, 0.0],
    [0.0, 0.0, 0.0, 1.0],
]
aligned_txt = [
    [0.98, 0.15, 0.0, 0.0],
    [0.10, 0.99, 0.0, 0.0],
    [0.0, 0.12, 0.98, 0.0],
    [0.0, 0.0, 0.10, 0.99],
]
shuffled_txt = [aligned_txt[1], aligned_txt[2], aligned_txt[3], aligned_txt[0]]
loss_aligned, sim_mat = mm.clip_symmetric_infonce(anchors, aligned_txt, temperature=0.07)
loss_shuffled, _ = mm.clip_symmetric_infonce(anchors, shuffled_txt, temperature=0.07)
diag_dominant = all(sim_mat[i][i] > max(sim_mat[i][j] for j in range(4) if j != i) for i in range(4))
report(
    "clip_symmetric_infonce",
    diag_dominant and loss_aligned < 0.05 and loss_shuffled > 10.0,
    f"aligned={loss_aligned:.4f} shuffled={loss_shuffled:.4f}",
)

# 3. SigLIP 成对二元对数损失独立求和单调性验证
sig_aligned = mm.siglip_pairwise_loss(anchors, aligned_txt, scale=12.0, bias=-6.0)
sig_shuffled = mm.siglip_pairwise_loss(anchors, shuffled_txt, scale=12.0, bias=-6.0)
report(
    "siglip_pairwise_loss",
    sig_aligned < sig_shuffled and sig_aligned < 0.1,
    f"aligned={sig_aligned:.4f} shuffled={sig_shuffled:.4f}",
)

# 4. 开放词汇提示词零样本图像分类检索验证
class_prompts = [
    [0.95, 0.10, -0.05, 0.0],  # 类别 0
    [0.05, 0.96, 0.10, 0.0],   # 类别 1
    [-0.10, 0.05, 0.97, 0.0],  # 类别 2
]
pred_idx, zs_scores = mm.clip_zeroshot_classify([0.08, 1.85, 0.15, 0.0], class_prompts)
report(
    "clip_zeroshot_classify",
    pred_idx == 1 and zs_scores[1] > 0.99,
    f"pred={pred_idx} top_cos={zs_scores[1]:.4f}",
)

# 5. 任意宽高比高分辨率动态网格匹配算法验证（横幅宽图、手机长截图与标准方图）
g_wide = mm.select_best_dynamic_grid(448, 1792, tile_size=448, max_tiles=6, tokens_per_tile=256)
g_tall = mm.select_best_dynamic_grid(1344, 448, tile_size=448, max_tiles=6, tokens_per_tile=256)
g_sq = mm.select_best_dynamic_grid(896, 896, tile_size=448, max_tiles=6, tokens_per_tile=256)
report(
    "dynamic_highres_tiling",
    g_wide == (1, 4, 1280) and g_tall == (3, 1, 1024) and g_sq == (2, 2, 1280),
    f"wide={g_wide} tall={g_tall} square={g_sq}",
)

# 6. DiT 零初始化自适应层归一化 adaLN-Zero 在训练起点严格退化为恒等映射验证
tokens_in = [[1.5, -0.5, 2.0, -1.0], [-0.8, 0.4, 1.2, -0.2]]
cond = [0.7, -1.3, 0.5]
d_tok = len(tokens_in[0])
w_zero = [[0.0 for _ in range(len(cond))] for _ in range(3 * d_tok)]
b_zero = [0.0 for _ in range(3 * d_tok)]
nonlinear_sub = lambda xs: [[math.tanh(2.5 * v + 0.9) for v in row] for row in xs]
out_init = mm.adaln_zero_block(tokens_in, cond, w_zero, b_zero, nonlinear_sub)
err_ident = max(abs(u - v) for r1, r2 in zip(tokens_in, out_init) for u, v in zip(r1, r2))
# 更新门控偏置 alpha 后残差调制分支平滑激活
b_active = [0.0] * (2 * d_tok) + [0.5] * d_tok
out_active = mm.adaln_zero_block(tokens_in, cond, w_zero, b_active, nonlinear_sub)
diff_active = max(abs(u - v) for r1, r2 in zip(tokens_in, out_active) for u, v in zip(r1, r2))
report(
    "dit_adaln_zero_identity",
    err_ident == 0.0 and diff_active > 0.1,
    f"init_err={err_ident:.1e} active_diff={diff_active:.4f}",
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
