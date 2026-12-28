# 神经架构搜索

## 本节逻辑脉络与核心问题

<!-- 大纲 神经架构搜索的框架与搜索策略 -->

![](fig/roadmap.svg){width=74%}

手工设计轻量网络试错漫长且难以跨芯片迁移，朴素自动搜索又面临高昂算力墙。本节依次剖析三要素与搜索策略、超网评估加速及硬件感知帕累托寻优。

## 神经架构搜索三要素闭环与搜索空间演进

![](fig/nas_triad.svg){width=74%}

搜索空间、搜索策略与性能评估构成正交闭环。链式宏观空间贴合硬件流水，微观单元空间易跨集迁移，分阶段层次化空间兼顾局部规整与跨阶段异构分工。

## 离散采样搜索与 DARTS 连续松弛双层优化

![](fig/darts_supernet.svg){width=74%}

强化学习与淘汰最老个体的老化进化将评估视作黑盒；DARTS 用 Softmax 概率连续混合候选算子并在训练集与验证集交替双层优化，单路径超网则压回单网显存。

## DARTS 混合边连续松弛前向与离散导出

::: {.并排 left=52%}
```python
def darts_mixed_edge(x_vec, alphas, ops):
    """按连续松弛概率对候选算子输出加权求和，得到混合边输出向量。"""
    probs = softmax_weights(alphas)
    out = [0.0] * len(x_vec)
    for p, op_fn in zip(probs, ops):
        y_vec = op_fn(x_vec)
        for i, val in enumerate(y_vec):
            out[i] += p * val
    return out
```

```python
def discretize_arch(edge_alphas, op_names):
    """搜索结束后在每条边上取架构权重最大的候选算子导出离散子网。"""
    chosen = []
    for alphas in edge_alphas:
        best_idx = max(range(len(alphas)), key=lambda k: alphas[k])
        chosen.append(op_names[best_idx])
    return chosen
```
:::

混合边按架构参数的 Softmax 概率线性叠加各候选分支输出，搜索收敛后逐边取最大值导出离散子网并抑制后期跳跃连接坍塌。

## 单路径均匀采样权重共享超网

<!-- 大纲 架构评估的加速 -->

```python
def spos_train_step(supernet_w, x_scalar, y_target, rng, lr=0.1):
    """单路径均匀采样超网训练步，每层仅激活并更新一条随机采样的候选分支。"""
    path = [rng.randrange(len(ops)) for ops in supernet_w]
    acts = [x_scalar]
    for l, op in enumerate(path):
        acts.append(acts[-1] * supernet_w[l][op])
    grad = 2.0 * (acts[-1] - y_target)
    for l in range(len(path) - 1, -1, -1):
        op, w_old = path[l], supernet_w[l][path[l]]
        supernet_w[l][op] = w_old - lr * grad * acts[l]
        grad = grad * w_old
    return path, (acts[-1] - y_target) ** 2
```

单路径均匀采样每步仅随机激活一条候选路径更新共享权重，消除多分支共适应偏差，冻结权重后重校准批归一化统计量即可零训练进化寻优。

## 一次训练全能网络渐进式收缩与免训练初筛

![](fig/ofa_shrinking.svg){width=74%}

渐进式收缩以最大母网为蒸馏教师，由大向小依次解锁弹性卷积核、阶段深度与重要性重排通道宽度；SynFlow 等免训练代理则提供毫秒级前置初筛。

## 逐层算子延迟查找表与无代理硬件感知搜索

<!-- 大纲 硬件感知架构搜索 -->

![](fig/hw_pareto_lut.svg){width=74%}

低 FLOPs 常因访存受限而偏慢；逐层延迟查找表以微秒级查表累加预测真机延迟并提供可微期望正则，配合双路二值门控实现大图无代理搜索。

## 硬件延迟查找表预测与双目标帕累托前沿提取

::: {.并排 left=52%}
```python
def predict_lut_latency(arch, latency_lut):
    """查逐层算子硬件查找表，累加预测端到端延迟、总计算量并统计峰值激活内存。"""
    total_ms = 0.0
    total_flops = 0.0
    peak_kb = 0.0
    for layer_idx, op_name in enumerate(arch):
        entry = latency_lut[(layer_idx, op_name)]
        total_ms += entry["latency_ms"]
        total_flops += entry["flops_m"]
        if entry["peak_kb"] > peak_kb:
            peak_kb = entry["peak_kb"]
    return {"latency_ms": round(total_ms, 3), "flops_m": round(total_flops, 2), "peak_kb": peak_kb}
```

```python
def pareto_frontier(candidates):
    """在最大化准确率、最小化实测延迟的双目标空间提取非支配帕累托最优前沿。"""
    ordered = sorted(candidates, key=lambda c: (c["latency_ms"], -c["acc"]))
    frontier = []
    best_acc = -1.0
    for cand in ordered:
        if cand["acc"] > best_acc:
            if frontier and frontier[-1]["latency_ms"] == cand["latency_ms"]:
                frontier[-1] = cand
            else:
                frontier.append(cand)
            best_acc = cand["acc"]
    return frontier
```
:::

查表累加快速评估延迟与峰值激活内存，按非支配关系过滤出帕累托最优前沿，为不同芯片自动定制异构骨干。
