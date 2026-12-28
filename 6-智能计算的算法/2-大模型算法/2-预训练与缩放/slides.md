# 预训练与缩放

## 本节逻辑脉络与核心问题

<!-- 大纲 预训练模型的演进 -->

![](fig/roadmap.svg){width=72%}

单任务监督训练受困于标注数据稀缺与分布局限。本节依次剖析因果自回归预训练基座演进、神经缩放定律与推理感知算力分配，以及现代开源基座的数据调度与数值稳定机制。

## 从双向掩码理解到因果自回归基座与涌现度量

![](fig/pretrain_evolution.svg){width=72%}

下一词元预测使序列全部位置同步回传梯度并统一上下文少样本提示接口；底层连续交叉熵损失平滑幂律下降，经多步精确匹配高次幂放大后在临界规模表现为宏观涌现跃迁。

## 稠密 Transformer 训练算力近似公式与序列边界

<!-- 大纲 缩放定律与算力分配 -->

```python
def transformer_train_flops_per_token(num_layers, d_model, d_ff, seq_len, swiglu=True):
    """计算稠密自回归 Transformer 非嵌入主干参数量与单词元训练浮点运算量。"""
    ffn_matrices = 3 if swiglu else 2
    n_params = num_layers * (4 * d_model * d_model + ffn_matrices * d_model * d_ff)
    linear_flops = 6 * n_params
    attn_flops = 12 * num_layers * seq_len * d_model
    total_flops = linear_flops + attn_flops
    approx_err = abs(total_flops - linear_flops) / total_flops
    return {"n_params": n_params, "linear_flops": linear_flops,
            "attn_flops": attn_flops, "total_flops": total_flops, "approx_rel_err": approx_err}
```

每个主干线性参数单词元前向贡献 $2$ 次浮点运算、反向贡献 $4$ 次运算；常规长度 $S \ll 6 d$ 时训练总算力满足 $C \approx 6 N D$，超长序列下 $12 L S d$ 注意力项将反超线性层。

## 等算力损失曲线与推理感知过度训练权衡

![](fig/scaling_isoflop.svg){width=72%}

最小化一次性训练算力要求参数量 $N$ 与词元数 $D$ 随预算按 $C^{0.5}$ 等比例同步扩张（词参比约 $20$）；计入海量在线推理请求后，全生命周期总算力最优解显著移向深度过度训练的紧凑小模型。

## 训练算力最优与全生命周期推理最优求解

::: {.并排 left=46%}
```python
def chinchilla_optimal_nd(c_budget, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """在固定训练算力 C = 6ND 下解析求解最小化幂律损失的最优参数量与词元数。"""
    a = beta / (alpha + beta)
    b = alpha / (alpha + beta)
    g_coeff = ((alpha * A) / (beta * B)) ** (1.0 / (alpha + beta))
    nd_budget = c_budget / 6.0
    return g_coeff * (nd_budget ** a), (nd_budget ** b) / g_coeff
```

```python
def select_inference_optimal_model(target_loss, infer_tokens, candidates_n,
                                   E=1.8172, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """给定目标验证损失与全生命周期累计推理词元数，求解总算力最低的模型规模。"""
    best = None
    for n in candidates_n:
        margin = target_loss - E - A / (n ** alpha)
        if margin <= 0.0:
            continue
        d_train = (B / margin) ** (1.0 / beta)
        c_total = 6.0 * n * d_train + 2.0 * n * infer_tokens
        rec = {"n_params": n, "d_train": d_train, "tokens_per_param": d_train / n, "c_total": c_total}
        if best is None or c_total < best["c_total"]:
            best = rec
    return best
```
:::

同为目标损失 $L = 1.974$，计入 $200\text{T}$ 在线推理词元使最优模型从 $72\text{B}$ 移向 $18\text{B}$（词参比升至 $1340$），在线推理降本 $75\%$。

## 多文档序列打包隔离与 WSD 分支续训调度

<!-- 大纲 开源大模型与预训练实践 -->

![](fig/packing_and_wsd.svg){width=72%}

无填充拼接打包配合位置归零与块对角掩码在零算力浪费下阻断跨文档污染；WSD 调度器解除余弦退火锁死总步数的限制，支持任意检查点分叉快速退火并切入高质退火语料。

## 块对角因果注意力掩码与三阶段学习率实现

::: {.并排 left=54%}
```python
def pack_documents_and_mask(docs, seq_len, eos_id=0):
    """将多篇变长文档拼接打包为定长序列，重置文档内位置并返回块对角因果掩码。"""
    tokens, doc_ids, pos_ids = [], [], []
    for d_idx, doc in enumerate(docs):
        for p_idx, tok in enumerate(list(doc) + [eos_id]):
            if len(tokens) < seq_len:
                tokens.append(tok)
                doc_ids.append(d_idx)
                pos_ids.append(p_idx)
    n_tok = len(tokens)
    mask = [[(doc_ids[i] == doc_ids[j]) and (j <= i) for j in range(n_tok)] for i in range(n_tok)]
    return tokens, doc_ids, pos_ids, mask
```

```python
def wsd_lr_schedule(step, warmup_steps, stable_end_step, decay_steps, peak_lr, min_lr=0.0):
    """计算预热—稳定—快速衰减（WSD）调度器在给定训练步的学习率。"""
    if step < warmup_steps:
        return peak_lr * (step / max(1, warmup_steps))
    if step < stable_end_step:
        return peak_lr
    progress = min(1.0, (step - stable_end_step) / max(1, decay_steps))
    return peak_lr - (peak_lr - min_lr) * progress
```
:::

左栏按同文档编号与因果时序构造块对角掩码；右栏在恒定稳定期内独立于终点步数运行，按需分叉启动线性退火。

## 混合精度损失尖峰诱因与算法级稳定配方

![](fig/loss_spike_stability.svg){width=72%}

注意力查询与键范数膨胀引发 Softmax 饱和震荡，词表输出对数几率整体漂移诱发配分函数上溢；逐头均方根 `QK-Norm` 与配分函数 `z-loss` 正则化分别从源头封堵两路数值失稳通道。

## 查询键均方根归一化与配分函数正则化实现

```python
def stabilize_qk_and_zloss(q_vec, k_vec, logits, target_id, use_qknorm=True, z_coeff=1e-4, eps=1e-6):
    """对比开启 QK-Norm 前后的注意力缩放内积，并计算叠加 z-loss 正则项的损失与梯度。"""
    d_head = len(q_vec)
    if use_qknorm:
        q_rms = math.sqrt(sum(v * v for v in q_vec) / d_head + eps)
        k_rms = math.sqrt(sum(v * v for v in k_vec) / d_head + eps)
        q_vec, k_vec = [v / q_rms for v in q_vec], [v / k_rms for v in k_vec]
    attn_logit = sum(a * b for a, b in zip(q_vec, k_vec)) / math.sqrt(d_head)
    m = max(logits)
    exps = [math.exp(z - m) for z in logits]
    log_z = m + math.log(sum(exps))
    probs = [e / sum(exps) for e in exps]
    z_grads = [2.0 * z_coeff * log_z * p for p in probs]
    return {"attn_logit": attn_logit, "log_z": log_z, "probs": probs,
            "total_loss": -logits[target_id] + log_z + z_coeff * (log_z ** 2), "z_grads": z_grads}
```

`QK-Norm` 将注意力内积严格约束在 $\sqrt{d_h}$ 以内，`z-loss` 则以梯度 $2 \lambda_z (\log Z) p_v$ 将漂移的对数配分函数拉回零点且不改变类别相对概率。
