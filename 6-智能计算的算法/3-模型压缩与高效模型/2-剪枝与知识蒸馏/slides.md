# 剪枝与知识蒸馏

## 本节逻辑脉络与核心问题

<!-- 大纲 剪枝粒度、准则与深度压缩 -->

![](fig/roadmap.svg){width=74%}

承接单参数低比特量化，本节沿削减冗余连接与跨模型知识迁移两条主线，依次剖析稀疏粒度与泰勒准则、深度压缩流水、大模型免重训剪枝及现代知识蒸馏。

## 稀疏粒度谱系与硬件加速权衡

![](fig/pruning_granularity.svg){width=75%}

非结构化剪枝自由度最高但访存不规则；`2:4` 半结构化剪枝以 2 比特局部索引对接稀疏张量核心获两倍吞吐；整通道结构化剪枝直接收缩为稠密小矩阵而在任意处理器上直获加速。

## 半结构化掩码与整通道稠密收缩实现

::: {.并排 left=50%}
```python
def prune_2to4_semistructured(weight):
    """对每行每连续 4 个元素执行 2:4 半结构化幅值剪枝，仅保留组内幅值最大的 2 个权重。"""
    pruned = []
    for row in weight:
        assert len(row) % 4 == 0, "列宽须为 4 的整数倍以对齐 2:4 分组"
        new_row = [0.0] * len(row)
        for g in range(0, len(row), 4):
            ranked = sorted(range(4), key=lambda k: (abs(row[g + k]), -k), reverse=True)
            for keep_idx in ranked[:2]:
                new_row[g + keep_idx] = row[g + keep_idx]
        pruned.append(new_row)
    return pruned
```

```python
def prune_structured_in_channels(weight, x_batch, keep_k):
    """按输入通道权重 L1 范数保留前 keep_k 列，将权重与输入直接物理收缩为稠密小矩阵。"""
    d_out, d_in = len(weight), len(weight[0])
    col_scores = [sum(abs(weight[i][j]) for i in range(d_out)) for j in range(d_in)]
    kept = sorted(
        sorted(range(d_in), key=lambda j: (col_scores[j], -j), reverse=True)[:keep_k]
    )
    w_dense = [[weight[i][j] for j in kept] for i in range(d_out)]
    x_dense = [[sample[j] for j in kept] for sample in x_batch]
    return w_dense, x_dense, kept
```
:::

`2:4` 剪枝在每连续 4 列内保留幅值最大的 2 个连接，整通道结构化剪枝则把存活列物理收缩为无零填充的稠密小张量。

## 泰勒展开剪枝准则、彩票假说与深度压缩

$$\Delta \mathcal{L} \approx g^\top \delta w + \frac{1}{2} \delta w^\top H \delta w \implies \mathcal{S}_i^{\text{mag}} = |w_i|,\quad \mathcal{S}_i^{(1)} = |w_i g_i|,\quad \mathcal{S}_i^{\text{OBS}} = \frac{w_i^2}{2 [H^{-1}]_{ii}}$$

- **准则演进与结构正则** 从各向同性幅值 $|w_i|$、非驻点一阶泰勒乘积 $|w_i g_i|$ 演进至海森逆联动补偿 OBS，通道剪枝常借批归一化缩放系数 $L_1$ 稀疏惩罚或 ADMM 交替投影诱导结构稀疏。
- **敏感度配比与彩票假说** 首末层高敏感度要求按敏感度扫描或强化学习（AMC）分配非均匀剪枝率并迭代微调；彩票假说证实稠密网内含重置回早期初始化即可单独训至高精度的中奖稀疏子网。
- **深度压缩三步协同流水** 依次串联迭代剪枝（相对列间距稀疏索引）、K 均值聚类量化码本共享与偏斜分布无损霍夫曼变长编码，实现数十倍无损模型体积缩减。

## 大语言模型离群激活与免微调一次性剪枝

<!-- 大纲 大模型免微调剪枝与弹性嵌套架构 -->

![](fig/wanda_sparsegpt.svg){width=75%}

百亿大模型难承全量重训且隐藏层存在高幅值离群激活通道；Wanda 以 $|W_{ij}| \cdot \|X_j\|_2$ 逐输出行打分自动保护离群通路，SparseGPT 则借输入共享海森逆实施逐列二阶补偿。

## 弹性嵌套子网与剪枝加蒸馏衍生模型族

![](fig/elastic_minitron.svg){width=75%}

原生嵌套架构（MatFormer）或后训练裁剪范式（Minitron）按校准激活重要性联合剔除冗余深层并沿前缀切片收缩宽度维度，辅以极少词元的轻量蒸馏即可衍生多档位紧凑基座模型族。

## 激活感知行剪枝与嵌套前馈切片实现

::: {.并排 left=50%}
```python
def wanda_row_prune(weight, calib_x, keep_per_row, use_wanda=True):
    """按 Wanda 准则 |W_ij| * ||X_j||_2（或纯幅值）逐输出行保留得分最高的前 keep_per_row 列。"""
    n_samples, d_in = len(calib_x), len(weight[0])
    act_l2 = [math.sqrt(sum(calib_x[n][j] ** 2 for n in range(n_samples))) for j in range(d_in)]
    out_w = []
    for row in weight:
        scores = [abs(row[j]) * (act_l2[j] if use_wanda else 1.0) for j in range(d_in)]
        top_cols = set(sorted(range(d_in), key=lambda j: (scores[j], -j), reverse=True)[:keep_per_row])
        out_w.append([row[j] if j in top_cols else 0.0 for j in range(d_in)])
    return out_w
```

```python
def extract_nested_ffn_submodel(w_up, w_down, neuron_scores, target_dim):
    """按中间神经元重要性重排并切片抽取中间维为 target_dim 的紧凑稠密前馈子网。"""
    inter_dim = len(w_up)
    order = sorted(range(inter_dim), key=lambda k: (neuron_scores[k], -k), reverse=True)
    kept = order[:target_dim]
    sub_w_up = [w_up[k][:] for k in kept]
    sub_w_down = [[row[k] for k in kept] for row in w_down]
    return sub_w_up, sub_w_down, kept
```
:::

Wanda 在免反向传播条件下将离群激活测试层的重构误差降低逾百倍，嵌套前馈切片则直接产出维度紧凑的纯稠密上下投影子矩阵。

## 高温软标签暗知识与多层次蒸馏架构

<!-- 大纲 知识蒸馏原理与大模型序列蒸馏 -->

![](fig/distillation_arch.svg){width=75%}

高温系数 $T > 1$ 软化教师输出以暴露非目标类间的相似暗知识，并配合可学习投影层对齐中间隐藏特征；自回归语言模型则借策略内自采样即时纠偏与长思维链轨迹蒸馏消除暴露偏差。

## 蒸馏损失温度平方补偿与序列散度模式选择

::: {.并排 left=50%}
```python
def kd_kl_loss_and_grad(student_logits, teacher_logits, temp):
    """计算温度 temp 下软标签 KL 散度蒸馏损失及其对学生对数几率的未缩放与 T^2 补偿梯度。"""
    p_s = softmax_temp(student_logits, temp)
    p_t = softmax_temp(teacher_logits, temp)
    kl_loss = sum(pt * math.log(pt / ps) for pt, ps in zip(p_t, p_s) if pt > 0.0)
    raw_grad = [(ps - pt) / temp for ps, pt in zip(p_s, p_t)]
    scaled_grad = [(temp ** 2) * g for g in raw_grad]
    return kl_loss, raw_grad, scaled_grad
```

```python
def discrete_kl_divergence(p_target, q_model, mode="forward", eps=1e-12):
    """计算离散分布间的前向 KL(P || Q)（均值寻求）或反向 KL(Q || P)（模式寻求）。"""
    if mode == "forward":
        return sum(
            p * math.log(max(p, eps) / max(q, eps)) for p, q in zip(p_target, q_model) if p > 0.0
        )
    if mode == "reverse":
        return sum(
            q * math.log(max(q, eps) / max(p, eps)) for p, q in zip(p_target, q_model) if q > 0.0
        )
    raise ValueError("mode must be 'forward' or 'reverse'")
```
:::

高温下软标签散度梯度按 $\frac{1}{C T^2}(z_c^{(s)} - z_c^{(t)})$ 衰减，须乘 $T^2$ 与硬标签对齐量级；反向 KL 以模式寻求锁定教师高置信主峰。
