# 剪枝与知识蒸馏

## 稀疏粒度谱系与硬件加速权衡
<!-- 大纲 稀疏粒度与剪枝实现 -->

![](fig/pruning_granularity.svg){width=64%}

- 非结构化剪枝自由度与精度上限最高，但随机列索引打断合并访存而难以在稠密矩阵单元上获益。
- 2:4 半结构化稀疏借 2 比特局部索引获两倍张量核心吞吐，整通道结构化剪枝则物理收缩为稠密小矩阵。

## 半结构化掩码与整通道物理收缩实现

::: {.并排 left=55%}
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

半结构化剪枝在每连续 4 列内保留前 2 大幅值连接，整通道剪枝则直接将权重与输入列宽物理缩减为 `keep_k`。

## 二阶泰勒展开准则与最优脑外科手术
<!-- 大纲 泰勒准则与深度压缩 -->

![](fig/obs_taylor.svg){width=64%}

- 幅值准则 $|w_i|$ 默认曲率各向同性，最优脑损伤 OBD 则以海森对角元 $\frac{1}{2} H_{ii} w_i^2$ 保护高曲率方向上的敏感小权重。
- 最优脑外科手术 OBS 利用全海森逆按 $\frac{w_i^2}{2 [H^{-1}]_{ii}}$ 筛选冗余参数，并借 $\delta w^*$ 联动补偿存活参数以抵消局部误差。

## 结构化稀疏诱导、敏感度配比与彩票假说

$$\mathcal{L}_{\text{slim}}(w, \gamma) = \mathcal{L}_{\text{task}}(w, \gamma) + \eta \sum_{c} |\gamma_c|, \qquad w^{(0)}_{\text{sub}} = w^{(0)} \odot m$$

- 通道缩放稀疏正则化对批归一化缩放系数 $\gamma_c$ 施加 $L_1$ 惩罚以压平次要通道，ADMM 则通过连续梯度更新与离散稀疏投影交替寻优。
- 深度网络首末层高度敏感而中间宽层冗余充裕，AMC 借助强化学习智能体在目标硬件实测延迟约束下自动搜索逐层保留比例。
- 彩票假说证实随机初始化稠密网内含中奖稀疏子网，将存活连接重置回原始初始化或极早期回滚权重即可单独从头训至原精度。

## 深度压缩三步协同无损流水线

![](fig/deep_compression.svg){width=64%}

- 迭代剪枝与重训先行剔除约九成连接并以相对列间距记录稀疏索引，随后利用 K 均值聚类量化令同层连接共享并微调浮点码本质心。
- 离线阶段对偏斜频次分布施加无损霍夫曼变长编码，实现 35 至 49 倍总压缩并使权重完整常驻低功耗片上高速缓存 SRAM。

## 大语言模型离群激活与免微调剪枝
<!-- 大纲 大模型剪枝与弹性架构 -->

![](fig/wanda_sparsegpt.svg){width=64%}

- 百亿大模型隐藏层存在高幅值离群激活通道，纯幅值剪枝会误删离群通道上数值较小但乘积贡献主导层输出的关键连接。
- SparseGPT 借行共享输入海森逆逐列二阶补偿，Wanda 则免求逆按 $|W_{ij}| \cdot \|X_{\cdot, j}\|_2$ 逐输出行排序而在零梯度回传下保护离群列。

## 激活感知免微调逐行剪枝实现

::: {.并排 left=55%}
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

- 前向扫描校准样本统计各输入通道激活的 $L_2$ 范数，全程无需任何反向传播梯度或海森矩阵求逆。
- 在每个输出神经元行内部独立按 $|W_{ij}| \cdot \|X_{\cdot, j}\|_2$ 排序，确保高幅离群列在每一行均获优先保留。
- 在含离群通道的 50% 稀疏校准测试中，重构均方误差由纯幅值准则的 $49.29$ 降至 $0.31$。
:::

## 弹性嵌套裁剪与轻量恢复蒸馏衍生模型族

![](fig/elastic_minitron.svg){width=64%}

- 原生嵌套架构在预训练期联合优化多个宽度前缀子网，后训练裁剪路线则按去层相似度剔除深层并按激活范数重排切片宽度维度。
- 物理收缩所得纯稠密子网以原基座为冻结教师，仅消耗原预训练词元量 1% 至 3% 的语料开展轻量蒸馏即可衍生多档位紧凑模型族。

## 弹性嵌套前馈子网物理切片实现

::: {.并排 left=55%}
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

- 依据校准集神经元激活重要性得分降序重排前馈中间维，截取前 `target_dim` 个核心神经元下标。
- 同步切片上投影矩阵输出行与下投影矩阵对应输入列，直接产出无零填充的紧凑稠密子层。
:::

## 高温软标签暗知识与多层次蒸馏架构
<!-- 大纲 知识蒸馏与序列对齐 -->

![](fig/kd_soft_targets.svg){width=64%}

- 高温系数 $T > 1$ 平滑教师输出分布以暴露非目标类间的语义亲疏暗知识，中间层则经训练期投影适配层 $g_\phi$ 对齐深层表征。
- 高温极限下软标签 KL 散度梯度按 $\frac{1}{C T^2}(z_c^{(s)} - z_c^{(t)})$ 衰减，联合训练目标必须显式乘 $T^2$ 以对齐硬标签梯度量级。

## 自回归语言模型序列蒸馏与暴露偏差消除

![](fig/llm_seq_kd.svg){width=64%}

- 多峰词表分布下反向 KL 散度凭模式寻求引导小容量学生锁定教师高置信主峰，避免前向 KL 均值寻求将概率摊入低谷区域。
- 策略内蒸馏令学生按自身分布自回归采样并由教师逐位即时纠偏以消除暴露偏差，长思维链轨迹蒸馏则迁移多步演绎推理能力。

## 温度平方梯度补偿与序列散度实现

::: {.并排 left=55%}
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

温度翻倍时 `raw_grad` 范数衰减至 $0.2507$ 而 `scaled_grad` 保持在 $1.0029$，反向散度则在双峰分布下赋予单峰锁定更低损失。
