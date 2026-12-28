# 微型机器学习与端侧学习

## 本节逻辑脉络与核心问题

<!-- 大纲 微型机器学习 -->

![](fig/roadmap.svg){width=74%}

微控制器无片外 DRAM 且仅具百 KB 级片上读写 SRAM。本节依次剖析微型协同推理与分块削峰、端侧反向激活稀疏更新以及静态编译训练引擎与持续学习防遗忘。

## 微控制器非对称存储与 MCUNet 协同设计

![](fig/mcu_hierarchy.svg){width=75%}

微控制器以 MB 级只读 Flash 存静态权重、百 KB 级读写 SRAM 存动态激活；TinyNAS 架构搜索与免解释器静态装箱的 TinyEngine 联合寻优以释放内存反哺精度。

## 按空间小块局部推进的分块推理削峰

![](fig/patch_inference.svg){width=75%}

浅层高分辨率扩张特征图垄断全网内存尖峰；分块推理沿感受野截取微小重叠输入块在片上串行跑完浅层多步，免存整张中间扩张图并将峰值压低数倍。

## 端侧反向激活内存瓶颈与稀疏更新辨析

<!-- 大纲 端侧训练的内存优化 -->

![](fig/sparse_update.svg){width=75%}

求权重梯度迫使前向输入激活驻留至反向阶段；仅调分类头表征受限，仅调偏置仍留深层门控态，中层截断配合按输入通道切片更新可在 256 KB 内保持高精度。

## 内存硬预算下的稀疏层与输入通道寻优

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

按输入通道子集 $S$ 切片更新权重时，$\partial \mathcal{L} / \partial W_{l,:,S} = g_{y_l} x_{l,S}^\top$ 仅需缓存被选中的输入通道切片，主机离线借分组背包规划在硬预算下最大化累积迁移增益。

## 编译期静态端侧训练引擎与持续学习路线

<!-- 大纲 端侧训练引擎与持续学习 -->

![](fig/compile_engine.svg){width=75%}

编译期引擎在主机离线展开反向图、裁剪冻结死节点并重排算子使梯度算完当即原地更新权重；面对流式数据分布漂移，端侧结合正则固化、潜在回放与轻量分支防遗忘。

## 量化感知梯度缩放消除全整数步长失配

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

直接在离散整数张量上求导更新会令实数等效步长扭曲 $s_W^2$ 与 $(s_W s_x)^2$ 倍；量化感知缩放预先乘回编译期已知的 $s_W^{-2}$ 与 $(s_W s_x)^{-2}$，零额外内存对齐全精度收敛轨迹。

## 弹性权重固化费舍尔惩罚抑制灾难性遗忘

::: {.并排 left=48%}
```python
def estimate_diagonal_fisher(weights, dataset):
    """在旧任务样本分布上按模型预测分布计算对角费舍尔信息重要度。"""
    fisher = [0.0] * len(weights)
    for x, _ in dataset:
        p = sigmoid(sum(w * xi for w, xi in zip(weights, x)))
        var_y = p * (1.0 - p)
        for i, xi in enumerate(x):
            fisher[i] += var_y * xi * xi
    return [f / len(dataset) for f in fisher]
```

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
:::

对角费舍尔信息 $F_i$ 锁定旧任务高曲率敏感维度并释放平坦冗余维度学习新任务，仅需在稀疏可训子集维护锚点。
