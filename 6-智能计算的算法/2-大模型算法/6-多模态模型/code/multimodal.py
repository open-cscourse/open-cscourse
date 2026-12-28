"""6.2.6 多模态模型配套教学示意代码（纯 Python 标准库实现）。"""
import math


def l2_normalize(vec, eps=1e-12):
    """将一维实数向量归一化为单位欧几里得范数向量。"""
    norm = math.sqrt(sum(v * v for v in vec))
    inv = 1.0 / max(norm, eps)
    return [v * inv for v in vec]


def vit_patchify_and_unshuffle(image, patch_size, merge_factor=2):
    """将 HxWxC 图像切分为 PxP 视觉块序列，并用像素重排做 r^2 倍词元压缩。"""
    H, W, C = len(image), len(image[0]), len(image[0][0])
    gh, gw = H // patch_size, W // patch_size
    vit_tokens = []
    for br in range(gh):
        for bc in range(gw):
            patch_vec = [
                image[br * patch_size + dr][bc * patch_size + dc][ch]
                for dr in range(patch_size)
                for dc in range(patch_size)
                for ch in range(C)
            ]
            vit_tokens.append(patch_vec)
    # 空间相邻 merge_factor x merge_factor 个视觉块折叠通道，词元数缩减为 1 / merge_factor^2
    merged_tokens = []
    for mr in range(0, gh, merge_factor):
        for mc in range(0, gw, merge_factor):
            merged = []
            for sr in range(merge_factor):
                for sc in range(merge_factor):
                    merged.extend(vit_tokens[(mr + sr) * gw + (mc + sc)])
            merged_tokens.append(merged)
    return vit_tokens, merged_tokens


def row_cross_entropy_diag(row_logits, target_idx):
    """在单行相似度得分上按数值稳定平移计算指向对角正样本的交叉熵损失。"""
    m = max(row_logits)
    exps = [math.exp(x - m) for x in row_logits]
    return -(row_logits[target_idx] - m) + math.log(sum(exps))


def clip_symmetric_infonce(img_embs, txt_embs, temperature=0.07):
    """计算双塔图文嵌入在温度缩放余弦相似度矩阵上的对称 InfoNCE 对比损失。"""
    u_norm = [l2_normalize(u) for u in img_embs]
    v_norm = [l2_normalize(v) for v in txt_embs]
    B = len(u_norm)
    sim = [
        [sum(a * b for a, b in zip(u_norm[i], v_norm[j])) / temperature for j in range(B)]
        for i in range(B)
    ]
    loss_i2t = sum(row_cross_entropy_diag(sim[i], i) for i in range(B)) / B
    loss_t2i = sum(
        row_cross_entropy_diag([sim[i][j] for i in range(B)], j) for j in range(B)
    ) / B
    return 0.5 * (loss_i2t + loss_t2i), sim


def siglip_pairwise_loss(img_embs, txt_embs, scale=10.0, bias=-10.0):
    """计算免除跨样本全局分母的 SigLIP 成对二元对数损失。"""
    u_norm = [l2_normalize(u) for u in img_embs]
    v_norm = [l2_normalize(v) for v in txt_embs]
    B, total = len(u_norm), 0.0
    for i in range(B):
        for j in range(B):
            z = 1.0 if i == j else -1.0
            dot = sum(a * b for a, b in zip(u_norm[i], v_norm[j]))
            m = -z * (scale * dot + bias)
            total += max(m, 0.0) + math.log1p(math.exp(-abs(m)))
    return total / (B * B)


def clip_zeroshot_classify(img_emb, class_txt_embs):
    """通过与各类别提示词文本向量的余弦相似度检索零样本预测类别下标。"""
    u = l2_normalize(img_emb)
    scores = [sum(a * b for a, b in zip(u, l2_normalize(v))) for v in class_txt_embs]
    return max(range(len(scores)), key=lambda k: scores[k]), scores


def select_best_dynamic_grid(height, width, tile_size=448, max_tiles=6, tokens_per_tile=256):
    """为任意宽高比高分辨率图像匹配有效覆盖最高且填充浪费最少的动态切图网格。"""
    best_key = None
    best_grid = (1, 1)
    for gh in range(1, max_tiles + 1):
        for gw in range(1, max_tiles + 1):
            if gh * gw > max_tiles:
                continue
            canvas_h, canvas_w = gh * tile_size, gw * tile_size
            scale = min(canvas_h / height, canvas_w / width)
            scaled_h, scaled_w = height * scale, width * scale
            # 超过原图真实分辨率的放大不计入新增有效信息，同时惩罚黑边填充面积
            eff_area = min(scaled_h, height) * min(scaled_w, width)
            pad_area = canvas_h * canvas_w - scaled_h * scaled_w
            cand_key = (round(eff_area, 4), -round(pad_area, 4))
            if best_key is None or cand_key > best_key:
                best_key = cand_key
                best_grid = (gh, gw)
    gh, gw = best_grid
    # 总视觉词元数包含 gh * gw 张局部高分辨率子图与 1 张全局缩略图
    total_visual_tokens = (gh * gw + 1) * tokens_per_tile
    return gh, gw, total_visual_tokens


def layer_norm_1d(vec, eps=1e-6):
    """对单个词元特征向量执行零均值单位方差层归一化。"""
    d = len(vec)
    mean = sum(vec) / d
    var = sum((x - mean) ** 2 for x in vec) / d
    inv_std = 1.0 / math.sqrt(var + eps)
    return [(x - mean) * inv_std for x in vec]


def adaln_zero_block(tokens, cond_vec, w_mod, b_mod, sublayer_fn):
    """扩散 Transformer 的零初始化自适应层归一化残差块（adaLN-Zero）。"""
    d = len(tokens[0])
    mod = [sum(w * c for w, c in zip(row, cond_vec)) + b for row, b in zip(w_mod, b_mod)]
    gamma, beta, alpha = mod[:d], mod[d : 2 * d], mod[2 * d : 3 * d]
    modulated = [
        [(1.0 + gamma[k]) * h[k] + beta[k] for k in range(d)]
        for h in (layer_norm_1d(tok) for tok in tokens)
    ]
    sub_out = sublayer_fn(modulated)
    return [[tok[k] + alpha[k] * sub[k] for k in range(d)] for tok, sub in zip(tokens, sub_out)]
