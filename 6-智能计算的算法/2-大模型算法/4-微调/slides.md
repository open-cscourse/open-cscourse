# 微调

## 多轮对话工具模板与响应掩码机制
<!-- 大纲 监督微调 -->

![](fig/sft_masking.svg){width=64%}

预训练基座仅拟合互联网自然文档的续写分布，监督微调借助 ChatML 特殊词元 `<|im_start|>`、`<|im_end|>` 以及 `<tool_call>`、`<tool_response>` 显式界定多轮对话与工具调用角色边界。前向传播时因果自注意力覆盖完整序列以无阻碍读取前序上下文，反向传播时将非助手生成段标签统一置为 $-100$，仅对助手正文、工具调用与末尾结束符 `<|im_end|>` 回传交叉熵梯度。

## 响应掩码损失与对数几率梯度屏蔽实现

::: {.并排 left=55%}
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

无论被屏蔽提示位置（`y == ignore_index`）的对数几率发生何种波动，其输出梯度向量始终严格为零，避免模型耗费容量死记系统提示或替用户伪造追问。

将每轮助手段末尾的 `<|im_end|>` 纳入有效计损集合同样关键，唯有对结束词元施加正向似然监督，解码器才能习得答完即停的终止边界。
:::

## 超表面对齐假说、序列打包偏差与全参壁垒

![](fig/packing_forgetting.svg){width=64%}

LIMA 超表面对齐假说证实模型的世界知识主要在预训练阶段习得，仅千余条高纯净度与高任务多样性示范即可对齐交互格式。多样本序列打包下，词元级平均令单条 2000 词元长文独占 $90.9\%$ 梯度权重而稀释短工具调用，样本级平均又将长文单词元权重压至短样本的 $1\%$；而 700 亿参数全参微调静态显存高达 1120 GB，且窄域无约束更新极易扭曲共享表征流形引发灾难性遗忘。

## 参数高效微调谱系与线上推理代价对比
<!-- 大纲 参数高效微调 -->

![](fig/peft_comparison.svg){width=64%}

参数高效微调冻结 $99\%$ 以上预训练主干权重而仅优化极少量增量参数，一举消除百吉字节级优化器状态与多租户副本开销。串联瓶颈 Adapter 因夹有非线性激活无法合并回原矩阵而增加串行核函数延迟，前缀调优直接挤占有效上下文窗口并增加每步键值缓存读取，唯有并联纯线性旁路 LoRA 支持离线原位合并以达成严格零额外推理延迟。

## 低秩适配非对称初始化与部署期原位合并

![](fig/lora_mechanics.svg){width=64%}

基于下游适配增量具有极低内在秩的性质，LoRA 在冻结权重 $W_0$ 旁并联低秩旁路 $\frac{\alpha}{r} B(A x)$，令 $A$ 高斯随机初始化、$B = 0$，既保证第 0 步 $\Delta W = 0$ 与基座严格等价，又使首步 $\nabla_B \mathcal{L} \neq 0$ 避开零梯度鞍点。缩放系数 $\alpha / r$（大秩场景下 rsLoRA 改用 $\alpha / \sqrt{r}$）解耦了秩选择与学习率调优，训练结束后按 $W_0 + \frac{\alpha}{r} B A$ 原位合并即可消除旁路开销。

## 低秩旁路前向传播与离线合并实现

::: {.并排 left=55%}
```python
def lora_forward(x, W0, A, B, alpha):
    """执行冻结主干 W0 与低秩旁路 (alpha / r) * B * (A * x) 的训练期前向计算。"""
    r = len(A)
    scale = alpha / r
    base_out = matvec(W0, x)
    low_rank_h = matvec(A, x)
    delta_out = matvec(B, low_rank_h)
    return [y0 + scale * dy for y0, dy in zip(base_out, delta_out)]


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

固定总可训参数预算时，将较小的秩均匀挂载到注意力与前馈网络全部线性投影层，下游泛化表现显著优于仅在查询和值矩阵上堆砌大秩。

单任务部署通过 `lora_merge` 原位覆盖主干权重保持零延迟，多租户并发服务则常驻单份只读 $W_0$ 并按请求动态叠加数十兆字节的 $(B_i, A_i)$ 插件。
:::

## 分块正态浮点与双重量化低秩适配

![](fig/qlora_memory.svg){width=64%}

QLoRA 针对只读主干按标准正态分布等概率分位点切分 64 元素小块执行 4 比特 NF4 非均匀量化，再经 8 比特双重量化将每参数均摊存储压低至 $4 + 8/64 + 32/(64 \times 256) \approx 4.127$ 比特（约 $0.516$ 字节）。算子执行时在片上缓存即时反量化为 BF16 完成高精度矩阵乘，反向梯度全部汇入原生 BF16 低秩旁路，并借助统一虚拟内存分页优化器防止长序列激活尖峰引发显存溢出。

## 三类微调模式的静态训练显存定量核算

::: {.并排 left=55%}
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

| 微调模式 | 7B 静态显存 | 70B 静态显存 |
|---|---|---|
| 全参数 AdamW | 112.00 GB | 1120.00 GB |
| BF16 主干 LoRA | 14.26 GB | 142.56 GB |
| NF4+DQ QLoRA | 3.87 GB | 38.67 GB |

按约 $0.23\%$ 可训旁路参数核算，QLoRA 将 700 亿参数模型静态显存压至 38.67 GB、70 亿参数模型压至 3.87 GB，使单张 48 GB 专业卡或消费级显卡足以独立微调大模型。
:::

## 幅度方向解耦与长窗口移位稀疏注意力
<!-- 大纲 微调前沿方法 -->

![](fig/dora_longlora.svg){width=64%}

DoRA 按输出通道显式拆解一维可训幅度向量 $m$ 与归一化低秩方向矩阵 $(W_0 + \frac{\alpha}{r} B A) / \|\cdot\|_c$，解除标准 LoRA 的幅度方向正相关束缚，配合 PiSSA 主奇异值初始化与 AdaLoRA 动态秩剪枝进一步逼近全参轨迹。LongLoRA 在训练期令两组注意力头错开半个窗口块长执行移位稀疏局部注意力，将算力降至 $\mathcal{O}(T \cdot w)$ 并同步解冻词嵌入与 RMSNorm 层以低成本扩展十万词元长窗口。

## 权重幅度与方向解耦合成前向实现

::: {.并排 left=55%}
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

初始取 $B = 0$ 且令 `m_vec` 等于基座各输出行向量的二范数时，`W_dora` 精确还原预训练矩阵 $W_0$，开销不足 $0.01\%$ 的幅度参数独立承担通道尺度伸缩。

微调完成后同样只需离线导出合并后的单一稠密矩阵 `W_dora`，线上推理保持严格零额外算子与零延迟增量。
:::

## 参数空间任务算术与三步去冲突模型合并

![](fig/ties_merging.svg){width=64%}

同源微调专家模型位于同一线性连通低损失盆地，任务算术利用任务向量 $\tau_k = \theta_k - \theta_{\text{pre}}$ 在参数空间直接合成多领域技能，但多专家朴素相加易受逾 $80\%$ 微小冗余噪声累加与同坐标正负异号拉锯抵消的损害。TIES 依次执行保留前 $p\%$ 显著幅值修剪、按代数和选举共识主符号以及同号不相交均值三步净化（常串联 DARE 高概率伯努利随机丢弃与 $(1-p)^{-1}$ 无偏重缩放），无需梯度训练即可稳健融合多项专长。

## 多专家去符号冲突合并实现与模仿微调边界

::: {.并排 left=55%}
```python
def ties_merge_task_vectors(base_vec, tuned_vecs, keep_ratio=0.5, scaling=1.0):
    """通过幅值修剪、共识主符号选举与同号均值合并融合多个下游微调专家模型。"""
    dim = len(base_vec)
    k_keep = max(1, int(round(dim * keep_ratio)))
    trimmed = []
    for vec in tuned_vecs:
        tau = [w - b for w, b in zip(vec, base_vec)]
        order = sorted(range(dim), key=lambda idx: abs(tau[idx]), reverse=True)
        keep_set = set(order[:k_keep])
        trimmed.append([tau[j] if j in keep_set else 0.0 for j in range(dim)])
    merged_tau = []
    for j in range(dim):
        col_sum = sum(t[j] for t in trimmed)
        if col_sum == 0.0:
            merged_tau.append(0.0)
            continue
        elected_sign = 1.0 if col_sum > 0.0 else -1.0
        agreed = [t[j] for t in trimmed if t[j] * elected_sign > 0.0]
        merged_tau.append(sum(agreed) / len(agreed) if agreed else 0.0)
    return [b + scaling * dt for b, dt in zip(base_vec, merged_tau)]
```

面对三个专家在同一坐标给出 $+0.80, +0.60, -0.50$ 的冲突增量，`ties_merge_task_vectors` 选出主符号 $+1$ 并剔除 $-0.50$，保留强劲的 $+0.70$ 而非被抵消至 $+0.30$。

纯模仿监督微调在陌生事实上强迫拟合易诱发幻觉、受制于教师强制曝光偏差且缺乏负样本偏好推斥，后训练必须继续衔接偏好对齐与强化学习。
:::
