# 预训练与缩放

## 双向掩码与因果自回归预训练的监督密度
<!-- 大纲 预训练模型的演进 -->

![](fig/supervision_density.svg){width=64%}

双向掩码预训练每步仅在约 $15\%$ 的遮盖位置产生损失梯度，且特殊掩码词元在下游真实输入中缺失。因果自回归预训练借助教师强制使序列 $100\%$ 位置同步回传梯度，并将各类下游任务统一为条件前缀续写。

## 上下文学习、思维链与涌现现象的度量关系

| 单步词元交叉熵损失 $\ell$ | 单步预测正确概率 $p = \exp(-\ell)$ | 十步串联精确匹配率 $P_{\text{exact}} \approx p^{10}$ |
| --- | --- | --- |
| $0.69$ | $50.0\%$ | $0.1\%$ |
| $0.16$ | $85.2\%$ | $20.2\%$ |
| $0.05$ | $95.1\%$ | $60.7\%$ |

上下文学习凭注意力读取前缀示范完成免梯度任务适配，思维链通过逐步写出中间推理词元延展测试时有效计算深度。底层连续交叉熵损失始终随算力对数平滑幂律下降，宏观涌现跳变主要源于多步离散精确匹配指标 $p^k$ 的高次幂非线性放大。

## 稠密解码器单词元训练算力账本与长度边界
<!-- 大纲 缩放定律与算力分配 -->

![](fig/flops_breakdown.svg){width=64%}

按一次乘加计 $2$ 次浮点运算，含 $N$ 个非嵌入主干线性参数的解码器单词元前向消耗 $2 N + 4 L S d$ 次运算，反向求导消耗两倍前向算力。常规窗口满足 $S \ll 6 d$ 时训练总算力近似为 $C \approx 6 N D$，超长窗口下 $12 L S d$ 注意力项将反超全部线性层。

## 单词元训练浮点运算量与近似误差核算

::: {.并排 left=55%}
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

以 $L = 32, d = 4096, d_{\text{ff}} = 11008$ 的 70 亿级模型为例，非嵌入主干参数量为 $N \approx 6.48 \times 10^9$。

当窗口长度 $S = 2048$ 时，$6 N$ 近似的相对误差仅为 $7.66\%$；当窗口扩展至 $S = 32768$ 时，自注意力运算占比跃升至 $57.0\%$。
:::

## 固定训练算力预算下的等算力损失曲线

![](fig/isoflop_chinchilla.svg){width=64%}

在双变量幂律损失 $L(N, D) = E + A N^{-\alpha} + B D^{-\beta}$ 与固定预算 $C = 6 N D$ 约束下，极值平衡条件要求模型近似误差与数据欠拟合误差按幂指数成比例。由于 $\alpha \approx \beta$，算力每扩大 $K$ 倍，最优参数量与训练词元数应同步各扩大约 $\sqrt{K}$ 倍，最优词参比稳定在 $20$ 附近。

## 计入在线服务的推理感知过度训练权衡

![](fig/inference_overtrain.svg){width=64%}

一次性离线训练最优并未计入模型部署上线后的累计在线推理算力 $2 N D_{\text{infer}}$。在固定目标验证损失下，用十余万亿词元深度过度训练更小参数规模的模型，可成倍降低在线显存占用、单步生成延迟与全生命周期总算力。

## 训练算力最优与全生命周期最优模型求解

::: {.并排 left=55%}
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

```python
def chinchilla_optimal_nd(c_budget, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """在固定训练算力 C = 6ND 下解析求解最小化幂律损失的最优参数量与词元数。"""
    a = beta / (alpha + beta)
    b = alpha / (alpha + beta)
    g_coeff = ((alpha * A) / (beta * B)) ** (1.0 / (alpha + beta))
    nd_budget = c_budget / 6.0
    return g_coeff * (nd_budget ** a), (nd_budget ** b) / g_coeff
```
:::

在目标损失 $L = 1.9744$ 下，计入 200T 在线推理词元使最优规模从 72B 移至 18B（词参比升至 $1340$），全周期总算力下降 $67\%$。

## 代表性预训练基座的词参比演进账本

| 代表性基座（年份） | 架构形态 | 总参数量 | 激活参数 | 训练词元 $D$ | 词元与激活参数比 | 缩放定位 |
| --- | --- | --- | --- | --- | --- | --- |
| GPT-3（2020） | 稠密解码器 | 175B | 175B | 0.30T | 1.7 | 早期偏重参数扩张 |
| Gopher（2021） | 稠密解码器 | 280B | 280B | 0.30T | 1.1 | 参数过剩而数据欠拟合 |
| Chinchilla（2022） | 稠密解码器 | 70B | 70B | 1.40T | 20.0 | 一次性训练算力最优 |
| Llama 3 8B（2024） | 稠密解码器 | 8.0B | 8.0B | 15.0T | 1875 | 面向部署深度过训练 |
| DeepSeek-V3（2024） | 稀疏混合专家 | 671B | 37.0B | 14.8T | 400 | 稀疏扩容与激活级过训练 |

现代开源基座已从早期不足 $2$ 倍词参比转向上千倍词参比的深度过度训练，或借助稀疏混合专家解耦模型总容量与单步激活开销。

## 多文档无填充序列打包与块对角因果掩码
<!-- 大纲 开源大模型与预训练实践 -->

![](fig/sequence_packing_mask.svg){width=64%}

变长文档追加结束符后直接首尾拼接，可彻底消除无效填充符带来的矩阵乘算力空转。打包时须在每篇新文档起始处将相对位置归零，并施加仅允许同文档前序词元可见的块对角因果掩码，阻断跨文档上下文污染。

## 三阶段学习率调度与任意检查点分叉退火

![](fig/wsd_schedule.svg){width=64%}

预热、稳定与衰减（WSD）调度器在长程稳定期内保持恒定峰值学习率，消除了余弦退火必须预先设定总训练步数的限制。研发团队可从任意稳定期检查点分叉出快速衰减分支并同步切入高质退火语料交付模型，同时主干可无缝续训。

## 序列打包掩码与三阶段学习率调度实现

::: {.并排 left=55%}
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

左栏按同文档编号与因果时序构造块对角掩码并重置位置；右栏实现独立于终点步数的稳定平台与按需线性衰减分支。

## 混合精度损失尖峰诱因与双路稳定防线

![](fig/loss_spike_stability.svg){width=64%}

低精度混合算术预训练中，深层查询键权重膨胀会诱发注意力指数单点饱和与雅可比脉冲梯度，输出层对数几率整体平移漂移会导致配分函数上溢。逐头均方根 QK-Norm 与配分函数 z-loss 正则项分别从源头封堵这两条数值发散通道。

## 逐头均方根归一化与配分函数正则代码实现

::: {.并排 left=55%}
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

逐头均方根 QK-Norm 将注意力缩放内积严格约束在 $\sqrt{d_h}$ 以内，彻底杜绝指数饱和。

输出层正则项 $\lambda_z (\log Z)^2$ 产生梯度 $2 \lambda_z (\log Z) p_v$，在不改变任意两词元相对概率比的前提下将 $\log Z$ 拉回零点附近。
:::
