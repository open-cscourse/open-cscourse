"""6.3.3 高效网络结构教学示意实现（纯 Python 标准库）。

涵盖五个核心机制
1. 标准卷积、深度可分离卷积与倒置残差线性瓶颈块的参数量及乘加量核算
2. 分组卷积后的无参数通道混洗（Channel Shuffle）跨组特征交换
3. 深度、宽度与分辨率协同放大的复合缩放定律（Compound Scaling）算力核算
4. 训练期三分支块向推理期单路密集 3x3 卷积的等价结构重参数化（RepVGG）
5. 推理期视觉词元奇偶二分软匹配动态合并（Token Merging, ToMe）与比例注意力修正
"""
import math


def conv_cost_profile(h, w, c_in, c_out, k=3, expand_ratio=6):
    """核算标准卷积、深度可分离卷积与倒置残差块的参数量及乘加量。"""
    std_params = c_in * c_out * k * k
    std_macs = h * w * std_params
    dsc_params = c_in * k * k + c_in * c_out
    dsc_macs = h * w * dsc_params
    c_mid = c_in * expand_ratio
    mb_params = c_in * c_mid + c_mid * k * k + c_mid * c_out
    mb_macs = h * w * mb_params
    return {"std": (std_params, std_macs), "dsc": (dsc_params, dsc_macs),
            "mbconv": (mb_params, mb_macs), "dsc_ratio": dsc_macs / std_macs}


def channel_shuffle(channels, groups):
    """将长度为 G * M 的通道序列按 (G, M) 转置为 (M, G) 实现无参数跨组混洗。"""
    total = len(channels)
    assert total % groups == 0, "channel count must be divisible by groups"
    per_group = total // groups
    shuffled = []
    for m in range(per_group):
        for g in range(groups):
            shuffled.append(channels[g * per_group + m])
    return shuffled


def compound_scale_cost(phi, alpha=1.2, beta=1.1, gamma=1.15):
    """按复合缩放系数 phi 计算网络深度、宽度、分辨率倍率与相对算力倍率。"""
    depth_mul = alpha ** phi
    width_mul = beta ** phi
    res_mul = gamma ** phi
    flops_mul = depth_mul * (width_mul ** 2) * (res_mul ** 2)
    return {"d": depth_mul, "w": width_mul, "r": res_mul, "flops_mul": flops_mul}


def repvgg_fuse_3branch(w3, b3, w1, b1, use_identity=True):
    """将已折叠批归一化的 3x3、1x1 与恒等三分支合并为单个等价 3x3 卷积核。"""
    c_out, c_in = len(w3), len(w3[0])
    w_eq = [
        [[[w3[o][i][r][c] for c in range(3)] for r in range(3)] for i in range(c_in)]
        for o in range(c_out)
    ]
    b_eq = [b3[o] + b1[o] for o in range(c_out)]
    for o in range(c_out):
        for i in range(c_in):
            w_eq[o][i][1][1] += w1[o][i]
        if use_identity and c_out == c_in:
            w_eq[o][o][1][1] += 1.0
    return w_eq, b_eq


def conv3x3_patch_forward(patch, w3, b3):
    """在形状为 [C_in][3][3] 的局部感受野块上执行一次 3x3 多通道卷积。"""
    c_out, c_in = len(w3), len(w3[0])
    out = []
    for o in range(c_out):
        acc = b3[o]
        for i in range(c_in):
            for r in range(3):
                for c in range(3):
                    acc += patch[i][r][c] * w3[o][i][r][c]
        out.append(acc)
    return out


def multibranch_patch_forward(patch, w3, b3, w1, b1, use_identity=True):
    """计算训练态 3x3 分支、1x1 中心分支与恒等映射分支的三路输出之和。"""
    out3 = conv3x3_patch_forward(patch, w3, b3)
    c_out, c_in = len(w1), len(w1[0])
    out1 = [
        b1[o] + sum(patch[i][1][1] * w1[o][i] for i in range(c_in))
        for o in range(c_out)
    ]
    out_id = [patch[o][1][1] if (use_identity and c_out == c_in) else 0.0 for o in range(c_out)]
    return [u + v + z for u, v, z in zip(out3, out1, out_id)]


def cosine_sim(u, v, eps=1e-12):
    """计算两个非零特征向量的余弦相似度。"""
    dot = sum(a * b for a, b in zip(u, v))
    nu = math.sqrt(sum(a * a for a in u))
    nv = math.sqrt(sum(b * b for b in v))
    return dot / max(nu * nv, eps)


def tome_merge_step(tokens, sizes, r):
    """利用奇偶二分软匹配合并最相似的 r 个源词元并同步更新词元覆盖权重。"""
    idx_a = list(range(0, len(tokens), 2))
    idx_b = list(range(1, len(tokens), 2))
    edges = [max((cosine_sim(tokens[a], tokens[b]), a, b) for b in idx_b) for a in idx_a]
    edges.sort(key=lambda item: item[0], reverse=True)
    w_sum = {i: [v * sizes[i] for v in tokens[i]] for i in range(len(tokens))}
    new_s = list(sizes)
    dropped = set()
    for _, a, b in edges[: min(r, len(edges))]:
        w_sum[b] = [u + v for u, v in zip(w_sum[b], w_sum[a])]
        new_s[b] += new_s[a]
        dropped.add(a)
    out_toks = [[v / new_s[i] for v in w_sum[i]] for i in range(len(tokens)) if i not in dropped]
    out_sizes = [new_s[i] for i in range(len(tokens)) if i not in dropped]
    return out_toks, out_sizes


def proportional_attention_scores(q_vec, k_vecs, sizes):
    """在词元合并后为注意力对数加上 log(s_j) 比例修正并计算归一化权重。"""
    d_head = len(q_vec)
    scale = 1.0 / math.sqrt(d_head)
    logits = [
        sum(q * k for q, k in zip(q_vec, kv)) * scale + math.log(s)
        for kv, s in zip(k_vecs, sizes)
    ]
    m = max(logits)
    exps = [math.exp(v - m) for v in logits]
    denom = sum(exps)
    return [e / denom for e in exps]
