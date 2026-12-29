# 神经架构搜索

## 异构硬件失配与神经架构搜索三要素闭环
<!-- 大纲 神经架构搜索的框架与搜索策略 -->

![](fig/nas_triad.svg){width=64%}

手工调配轻量网络在跨芯片迁移时常偏离最优效率区间，而朴素离散搜索独立训练上万个子网又需消耗数千加速卡日算力。神经架构搜索通过正交拆解搜索空间、搜索策略与性能硬件评估模块构建自动化双层寻优闭环。

## 三代搜索空间演进与硬件流水亲和度

![](fig/search_spaces.svg){width=64%}

链式宏观空间紧贴硬件串行流水但随层数增加发生组合爆炸，重复单元微观空间压缩了自由度却易拼出高访存延迟的多路并联碎片拓扑。分阶段层次化空间约束阶段内重复同构块并允许跨阶段异构分工，兼顾搜索效率与真机吞吐。

## 强化学习策略梯度与老化进化抗噪机制

![](fig/aging_evolution.svg){width=64%}

强化学习用自回归循环神经网络采样架构编码，并减去历史奖励移动基线以降低策略梯度方差。老化进化按先进先出顺序强制淘汰队首最老个体，防止短周期训练中偶获虚高随机噪声分数的平庸拓扑长期垄断父代。

## 可微连续松弛与双层交替梯度寻优

::: {.并排 left=55%}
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


def discretize_arch(edge_alphas, op_names):
    """搜索结束后在每条边上取架构权重最大的候选算子导出离散子网。"""
    chosen = []
    for alphas in edge_alphas:
        best_idx = max(range(len(alphas)), key=lambda k: alphas[k])
        chosen.append(op_names[best_idx])
    return chosen
```

可微架构搜索以归一化指数概率线性混合候选算子，在训练集更新算子权重、验证集更新架构参数的双层优化中交替求导。针对后期无参恒等支路梯度直通引发的跳跃连接坍塌，工程上常结合海森特征值早停、跳连随机丢弃或退火硬采样加以抑制。
:::

## 连续混合超网与单路径权重共享超网对比
<!-- 大纲 架构评估的加速 -->

![](fig/darts_supernet.svg){width=64%}

全分支连续混合超网需在显存中同时驻留全部候选算子激活特征图，显存占用随候选算子数线性膨胀。单路径权重共享超网让全体候选子网复用同一母图参数，每步仅激活唯一采样路径，使运行时显存回落至单网量级。

## 单路径均匀采样超网与批归一化重校准

::: {.并排 left=55%}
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

第一阶段每步在各层均匀随机采样单条分支前向并更新参数，消除控制器偏置与多分支权重共适应耦合。第二阶段彻底冻结超网权重，评估特定候选子网前先抽取数千张训练样本执行无梯度纯前向传播，重校准批归一化均值与方差以恢复真实排名相关性。
:::

## 一次训练全能网络的四阶段渐进式收缩

![](fig/ofa_shrinking.svg){width=64%}

一次训练全能网络在分辨率、深度、核尺寸与通道宽度四维嵌套共享同一份核心权重切片。通过由完整最大母网出发依次解锁弹性核线性变换、前缀弹性深度与按 $L_1$ 范数重排的弹性通道，并在全程辅以母网软标签在线蒸馏，彻底化解大小子网梯度冲突。

## 免训练零样本突触流代理与前置初筛

::: {.并排 left=55%}
```python
def synflow_proxy_score(layer_weights):
    """免训练零样本 SynFlow 代理打分，在全一输入与绝对值权重下汇总突触显著性。"""
    abs_mats = [[[abs(w) for w in row] for row in mat] for mat in layer_weights]
    acts = [[1.0] * len(abs_mats[0][0])]
    for mat in abs_mats:
        nxt = [sum(w * a for w, a in zip(row, acts[-1])) for row in mat]
        acts.append(nxt)
    grad = [1.0] * len(acts[-1])
    score = 0.0
    for idx in range(len(abs_mats) - 1, -1, -1):
        mat = abs_mats[idx]
        prev_act = acts[idx]
        prev_grad = [0.0] * len(prev_act)
        for r, row in enumerate(mat):
            for c, w_abs in enumerate(row):
                score += w_abs * (grad[r] * prev_act[c])
                prev_grad[c] += grad[r] * w_abs
        grad = prev_grad
    return score
```

免训练突触流代理在移除批归一化并对全体权重取绝对值后送入全一张量，仅凭一次前向反向传播汇总 $\sum_l \langle |\theta_l|, \partial \mathcal{R} / \partial |\theta_l| \rangle$。该指标消除了正负号抵消并敏锐捕捉断层咽喉，适合作为秒级前置粗筛漏斗剔除退化拓扑。
:::

## 逐层算子延迟查找表与可微期望延迟正则
<!-- 大纲 硬件感知架构搜索 -->

![](fig/lut_latency.svg){width=64%}

低浮点运算量算子常因片外访存带宽受限或硬件并行槽位填充不足而在真机上执行缓慢。分阶段链式空间只需在目标芯片离线实测数百项单层算子开销建立延迟查找表，即可支撑微秒级离散延迟累加预测与连续松弛下的平滑可微延迟正则。

## 硬件延迟查表累加与连续期望延迟实现

::: {.并排 left=55%}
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


def expected_lut_latency(layer_probs, op_names, latency_lut):
    """计算连续松弛架构分布下的可微期望硬件延迟，供硬件感知梯度搜索使用。"""
    exp_ms = 0.0
    for layer_idx, probs in enumerate(layer_probs):
        for p, op_name in zip(probs, op_names):
            exp_ms += p * latency_lut[(layer_idx, op_name)]["latency_ms"]
    return exp_ms
```

查表函数同步统计累加推理耗时与逐层最大激活内存峰值，遇到跨层算子融合编译时则升级为核级机器学习延迟预测器。结合路径二值化单路训权重、双路更架构的无代理门控，算法可直接在大分辨率目标数据集上开展端到端硬件感知寻优。
:::

## 精度与真机延迟双目标帕累托最优前沿

![](fig/pareto_hardware.svg){width=64%}

多目标空间内全体不被其他候选点同时在更高准确率与更低延迟上压制的非支配解构成帕累托最优前沿。与一次训练全能超网结合后，适配新芯片仅需数分钟采集新查找表并运行进化搜索，即可零重训导出覆盖全延迟区间的专属前沿模型族。

## 帕累托前沿线性提取与跨芯片拓扑适配规律

::: {.并排 left=55%}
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

不同芯片微架构塑造出截然不同的前沿拓扑，宽并行服务器 GPU 偏好浅而宽且浅中期采用融合常规卷积的结构以充分利用矩阵单元吞吐。移动处理器偏好深而瘦的深度可分离结构并将大核集中于深层低分辨率阶段，微控制器则在千字节级片上内存硬约束下自动压低浅层扩展比以削平激活内存峰值。
:::
