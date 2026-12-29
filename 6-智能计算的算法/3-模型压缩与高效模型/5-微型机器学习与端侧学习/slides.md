# 微型机器学习与端侧学习

## 微控制器的非对称片上存储墙
<!-- 大纲 微型机器学习 -->

![](fig/mcu_asymmetric_memory.svg){width=64%}

裸机微控制器无片外动态随机存取存储器，仅配备兆字节级只读闪存存放静态量化权重，以及数百千字节片上静态随机存取存储器承载动态激活。

轻量网络经八比特整数量化后权重可装入只读闪存，但浅层单个高分辨率扩张卷积块的瞬时读写激活仍高达 2800 KB，超出 320 KB 硬上限八倍以上。

## MCUNet 架构搜索与编译期引擎协同闭环

![](fig/mcunet_codesign.svg){width=64%}

传统运行时解释器需将冗余算子编入闪存并在片上内存中常驻维护图拓扑描述符表，挤占数十千字节宝贵空间且无法适配芯片存储配比。

MCUNet 将按芯片双硬顶定制搜索空间的 TinyNAS 与剥离解释器、静态生存期装箱及原地深度卷积的 TinyEngine 耦合寻优，将省出的三分之二内存反哺给更高分辨率与通道宽度。

## 按空间小块局部推进的分块推理削峰

![](fig/patch_inference.svg){width=64%}

逐层全图执行迫使浅层同时驻留整张高分辨率通道扩张特征图，卡住整颗芯片的内存上限，而占总层数八成的中深层运行时七成以上片上内存处于闲置状态。

分块局部推理将早期阶段末端紧凑特征图划分为 $p \times p$ 小块，每次仅截取局部重叠输入块在片上微型缓冲内串行跑完早期多层，将峰值激活压低四至八倍。

## 逐层全图执行与分块局部推理内存对比

::: {.并排 left=55%}
```python
def layerwise_stage_infer(x, kernels):
    """传统逐层全图推理，统计乒乓双缓冲机制下的峰值读写激活元素个数。"""
    cur = x
    peak_elems = 0
    for ker in kernels:
        nxt = valid_conv3x3_relu(cur, ker)
        cur_elems = len(cur) * len(cur[0]) * len(cur[0][0])
        nxt_elems = len(nxt) * len(nxt[0]) * len(nxt[0][0])
        peak_elems = max(peak_elems, cur_elems + nxt_elems)
        cur = nxt
    return cur, peak_elems
```

沿感受野反向递推局部依赖窗口尺寸 $h_{l-1} = (h_l - 1)s_l + k_l$，连续 $M$ 层无填充 $3 \times 3$ 卷积仅需截取 $(p + 2M) \times (p + 2M)$ 输入小块。

在三层卷积示例中，分块推理在输出逐元素严格零误差的前提下将峰值激活从 $11{,}584$ 个元素压缩至 $2624$ 个元素，配合感受野重分配将边界重复运算控制在总计算量的 10% 以内。
:::

## 反向传播激活驻留与四类部分更新账本
<!-- 大纲 端侧训练的内存优化 -->

![](fig/partial_update_comparison.svg){width=64%}

计算权重梯度 $g_{W_l} = g_{y_l} x_l^\top$ 迫使前向输入激活 $x_l$ 驻留片上内存直至反向回退至该层，全量微调与朴素低秩适配均需保存完整前向激活而严重越界。

仅调末端分类头表征失配严重，仅调全网偏置仍须缓存浅层高分辨率门控掩码，中层反传截断配合深层稀疏通道更新可在 256 KB 预算内兼顾低缓存开销与高迁移精度。

## 按输入通道子集切片缩减前向保存激活

![](fig/input_channel_slicing.svg){width=64%}

沿输出通道切分权重行时，求取可训行梯度仍需乘上包含全部 $C_{\text{in}}$ 个通道的完整输入张量，前向激活缓存体积没有任何减少。

沿输入通道子集 $S$ 切分权重列时，可训列梯度 $\partial \mathcal{L} / \partial W_{l,:,S} = g_{y_l} x_{l,S}^\top$ 仅依赖被选中的输入通道切片，使前向激活缓存与可训权重副本同步缩减至比例 $r$。

## 内存硬预算下的稀疏层与通道动态规划

::: {.并排 left=55%}
```python
def select_sparse_update_plan(candidates, sram_budget):
    """在给定片上内存预算下，利用分组动态规划挑选精度增益最大的稀疏层与通道比例。"""
    by_layer = {}
    for layer_idx, ratio, acc_gain, cost_bytes in candidates:
        by_layer.setdefault(layer_idx, []).append((ratio, acc_gain, cost_bytes))
    dp = {0: (0.0, {})}
    for layer_idx in sorted(by_layer):
        nxt_dp = dict(dp)
        for used_b, (gain_so_far, plan_so_far) in dp.items():
            for ratio, gain, cost in by_layer[layer_idx]:
                nb, ng = used_b + cost, gain_so_far + gain
                if nb <= sram_budget and (nb not in nxt_dp or ng > nxt_dp[nb][0]):
                    nxt_dp[nb] = (ng, {**plan_so_far, layer_idx: ratio})
        dp = nxt_dp
    best_cost, (best_gain, best_plan) = max(dp.items(), key=lambda kv: (kv[1][0], -kv[0]))
    return {"gain": round(best_gain, 4), "cost_bytes": best_cost, "plan": best_plan}
```

开发主机离线剖析各候选层在不同通道更新比例下的边际精度增益与字节开销，通过分组背包动态规划在片上预算内最大化总迁移增益。

在五层微控制器骨干上，稀疏计划将总训练内存从全量微调的 $371{,}354\text{ B}$ 压低至 $55{,}562\text{ B}$。
:::

## 量化感知梯度缩放消除全整数步长失配
<!-- 大纲 端侧训练引擎与持续学习 -->

::: {.并排 left=55%}
```python
def qas_quantized_sgd_step(q_w, s_w, q_b, s_x, grad_qw, grad_qb, lr, use_qas=True):
    """对比朴素整数梯度更新与量化感知缩放（QAS）修正后的定点权重偏置更新。"""
    s_b = s_w * s_x
    w_fix = (1.0 / (s_w * s_w)) if use_qas else 1.0
    b_fix = (1.0 / (s_b * s_b)) if use_qas else 1.0
    new_qw = [max(-127, min(127, int(round(q - lr * w_fix * g)))) for q, g in zip(q_w, grad_qw)]
    new_qb = [int(round(q - lr * b_fix * g)) for q, g in zip(q_b, grad_qb)]
    return new_qw, new_qb, [q * s_w for q in new_qw], [q * s_b for q in new_qb]
```

裸机微控制器无法承担单精度浮点主权重与动量缓冲区，直接在离散整数变量上求导更新会令实数空间有效步长扭曲 $s_W^2$ 与 $(s_W s_x)^2$ 倍。

量化感知梯度缩放在编译期预先乘回已知因子 $s_W^{-2}$ 与 $(s_W s_x)^{-2}$，零额外内存恢复全精度随机梯度下降收敛轨迹。
:::

## 编译期静态端侧训练引擎四步优化流水线

![](fig/tte_compile_pipeline.svg){width=64%}

编译期静态端侧训练引擎在开发主机离线展开显式符号反向图并折叠梯度缩放常数，整块剪除浅层截断点上游的死节点并将激活保存算子切片至子集 $S$。

通过算子重排在每层算出局部梯度后当即原地改写权重并释放保存激活，配合全图生存期静态装箱生成定点单指令多数据裸机 C 核函数，削减二十倍以上运行时内存。

## 端侧流式持续学习的三条防遗忘路线

![](fig/continual_learning_routes.svg){width=64%}

现场流式学习无法保留全量历史原始数据，直接在新任务样本上无约束梯度下降会覆写旧任务关键共享权重而引发灾难性遗忘。

弹性权重固化适用于零样本缓存的连续域适应，冻结交界处潜在特征回放适用于类别增量边界校准，参数隔离轻量分支适用于工况显式已知的零遗忘切换。

## 弹性权重固化费舍尔惩罚抑制灾难性遗忘

::: {.并排 left=55%}
```python
def train_continual_ewc(w_init, dataset, lr, steps, fisher=None, w_anchor=None, ewc_lambda=0.0):
    """带弹性权重固化（EWC）二次正则惩罚的端侧流式适应更新。"""
    w = list(w_init)
    for _ in range(steps):
        grad = [0.0] * len(w)
        for x, y in dataset:
            err = sigmoid(sum(wi * xi for wi, xi in zip(w, x))) - y
            for i, xi in enumerate(x):
                grad[i] += err * xi / len(dataset)
        if fisher is not None and w_anchor is not None and ewc_lambda > 0.0:
            for i in range(len(w)):
                grad[i] += ewc_lambda * fisher[i] * (w[i] - w_anchor[i])
        w = [wi - lr * gi for wi, gi in zip(w, grad)]
    return w
```

对角费舍尔信息 $F_i$ 度量旧任务收敛点处的参数曲率刚度，二次惩罚项 $\frac{\lambda}{2} \sum_i F_i (\theta_i - \theta_{A,i}^*)^2$ 锚定高敏感维度并引导新任务利用平坦冗余维度完成适应。

结合稀疏通道更新后，只读闪存主干天然免疫遗忘，仅需在数千个稀疏可训参数上维护旧锚点与费舍尔权重。
:::
