# 微调

## 本节逻辑脉络与核心问题

<!-- 大纲 监督微调 -->

![](fig/roadmap.svg){width=74%}

预训练基座仅拟合互联网文档续写分布，全参数微调又面临显存高墙与灾难性遗忘。本节依次剖析指令监督微调与响应掩码、低秩适配与 4 比特双重量化微调，以及权重幅度方向解耦、长窗口微调与无梯度模型合并。

## 多轮对话工具模板与响应掩码损失屏蔽

![](fig/sft_masking.svg){width=75%}

ChatML 模板以特殊词元标定系统、用户、工具与助手边界；前向因果自注意力横跨完整序列读取上下文，反向传播将非助手生成段标签统一置为 `-100`，仅对助手正文、工具调用与结束符 `<|im_end|>` 计算损失梯度。

## 响应掩码梯度核验、超表面对齐与遗忘权衡

```python
def masked_sft_loss_and_grad(logits_seq, labels_seq, ignore_index=-100):
    """仅对非 ignore_index 的助手回复词元计算平均交叉熵损失及对数几率梯度。"""
    n_valid = max(sum(1 for y in labels_seq if y != ignore_index), 1)
    total_loss, grads = 0.0, []
    for z, y in zip(logits_seq, labels_seq):
        if y == ignore_index:
            grads.append([0.0] * len(z))
            continue
        exps = [math.exp(v - max(z)) for v in z]
        probs = [e / sum(exps) for e in exps]
        total_loss -= math.log(max(probs[y], 1e-15))
        grads.append([(p - (1.0 if i == y else 0.0)) / n_valid for i, p in enumerate(probs)])
    return total_loss / n_valid, grads
```

被屏蔽提示位置的输出梯度恒为零；LIMA 超表面对齐假说证实少量高纯净度多样化示范即可激活交互格式，避免窄域全参微调扭曲通用知识流形。

## 参数高效微调谱系与低秩适配零延迟合并

<!-- 大纲 参数高效微调 -->

![](fig/lora_peft.svg){width=73%}

串联 Adapter 因含非线性激活无法合并而增加串行延迟，前缀调优挤占上下文窗口；并联线性旁路 LoRA 令 $A$ 随机初始化、$B = 0$ 达成第 0 步零扰动等价并打破全零鞍点，部署前原位合并实现严格零额外推理延迟。

## LoRA 低秩旁路前向与部署期原位合并

::: {.并排 left=50%}
```python
def lora_forward(x, W0, A, B, alpha):
    """执行冻结主干 W0 与低秩旁路 (alpha / r) * B * (A * x) 的训练期前向计算。"""
    r = len(A)
    scale = alpha / r
    base_out = matvec(W0, x)
    low_rank_h = matvec(A, x)
    delta_out = matvec(B, low_rank_h)
    return [y0 + scale * dy for y0, dy in zip(base_out, delta_out)]
```

```python
def lora_merge(W0, A, B, alpha):
    """推理部署前将低秩增量原位合并回主干权重 W_merged = W0 + (alpha / r) * B * A。"""
    r = len(A)
    scale = alpha / r
    d_out, d_in = len(W0), len(W0[0])
    return [
        [
            W0[i][j] + scale * sum(B[i][k] * A[k][j] for k in range(r))
            for j in range(d_in)
        ]
        for i in range(d_out)
    ]
```
:::

缩放因子 $\alpha / r$ 解耦了秩 $r$ 与学习率调优；训练完成后将 $\frac{\alpha}{r} B A$ 一次性加回 $W_0$，线上推理计算图与原基座完全一致。

## QLoRA 4 比特 NF4 双重量化与显存账本

![](fig/qlora_memory.svg){width=73%}

QLoRA 将只读冻结主干按正态等概率分位点分块压为 4 比特 NF4，经双重量化压至约 `4.13 bit`/参数；算子在片上即时反量化为 BF16 计算，全部梯度专一更新 BF16 旁路并由统一虚拟内存分页优化器兜底峰值显存。

## 三种微调模式的静态训练显存定量核算

```python
def estimate_finetune_memory_bytes(num_params, trainable_params, mode="full",
                                   block_size=64, dq_group_size=256):
    """核算全参数混合精度微调、BF16-LoRA 与 NF4 双重量化 QLoRA 的静态训练显存字节数。"""
    if mode == "full":
        return int(num_params * 16)  # 2B 权重 + 2B 梯度 + 12B FP32 AdamW 状态
    if mode == "lora_bf16":
        return int(num_params * 2 + trainable_params * 16)
    if mode == "qlora_nf4":
        bits_per_param = 4.0 + (8.0 / block_size) + (32.0 / (block_size * dq_group_size))
        frozen_bytes = math.ceil(num_params * bits_per_param / 8.0)
        return int(frozen_bytes + trainable_params * 16)
    raise ValueError(f"unknown mode {mode}")
```

700 亿参数模型静态显存由全参 `1120.0 GB`、半精度 LoRA `142.6 GB` 降至 QLoRA `38.7 GB`，70 亿模型降至 `3.87 GB`，单卡即可微调。

## DoRA 幅度方向解耦与参数空间模型合并

<!-- 大纲 微调前沿方法 -->

![](fig/dora_merging.svg){width=73%}

DoRA 显式拆解可训幅度向量与低秩方向矩阵以逼近全参轨迹，LongLoRA 借助半块移位稀疏局部注意力与解冻嵌入归一化层扩展长窗口；TIES 与 DARE 在参数空间消除噪声与符号抵消，实现零梯度多专家合并。

## DoRA 解耦前向与纯模仿微调的固有边界

```python
def dora_merge_and_forward(x, W0, A, B, m_vec, alpha, eps=1e-12):
    """按输出通道解耦可训练幅度向量 m_vec 与低秩方向矩阵 V = W0 + (alpha / r) * B * A。"""
    V = lora_merge(W0, A, B, alpha)
    W_dora = []
    for m_i, row_v in zip(m_vec, V):
        norm_i = math.sqrt(sum(v * v for v in row_v)) + eps
        W_dora.append([m_i * (v / norm_i) for v in row_v])
    return W_dora, matvec(W_dora, x)
```

DoRA 训练结束后同样可离线合并为单一矩阵 `W_dora` 保持零推理延迟；鉴于纯模仿监督微调强迫拟合陌生事实易诱发幻觉、存在自回归曝光偏差且缺乏负样本偏好抑制，后训练须继续衔接 6.2.5 偏好对齐与强化学习。
