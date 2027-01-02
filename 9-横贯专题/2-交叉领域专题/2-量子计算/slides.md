# 量子计算

## 单比特布洛赫球面、贝尔纠缠与不可克隆
<!-- 大纲 量子比特、逻辑门与干涉算法 -->

![](fig/bloch_entanglement.svg){width=55%}

单量子比特由布洛赫球面极角与相对相位刻画；$n$ 比特张量积构成 $2^n$ 维复空间，行列式非零态构成不可分解纠缠，演化线性性则导致未知叠加态不可克隆。

## 振幅相长相消干涉与算法加速边界

![](fig/interference_grover_qft.svg){width=55%}

单次玻恩测量仅随机坍缩输出一个结果，量子加速仰赖酉门令错误路径反相抵消、目标路径同相放大：Grover 无结构搜索仅具 $\Theta(\sqrt{N})$ 二次加速，Shor 算法借 QFT 周期干涉以 $O(b^3)$ 攻破 RSA 与椭圆曲线。

## Grover 相位翻转与均值扩散振幅放大实现

::: {.并排 left=58%}
```python
def grover_search_probs(
    n_qubits: int, marked_index: int, num_iters: int
) -> list[float]:
    """执行 Grover 相位翻转与均值反射振幅放大，返回各计算基态的玻恩测量概率。"""
    dim = 1 << n_qubits
    state = zero_state(n_qubits)
    for q in range(n_qubits):
        state = apply_single_qubit_gate(state, GATE_H, q, n_qubits)
    for _ in range(num_iters):
        state[marked_index] = -state[marked_index]
        mean_amp = sum(state) / dim
        state = [2.0 * mean_amp - amp for amp in state]
    return [abs(amp) ** 2 for amp in state]
```

交替施加相位翻转预言机与均值扩散反射，每步将状态向量向目标轴旋转 $2\theta$；在 $N = 16$ 空间仅 3 轮即可将命中概率由 6.25% 放大至 96.13%，对称密钥扩至 AES-256 即可稳守抗量子安全。
:::

## 主流物理量子硬件平台路线折中对比
<!-- 大纲 物理硬件、拓扑编译与表面码容错 -->

| 硬件技术路线 | 物理载体与工作温区 | 单双比特门耗时 | 相干时间 $T_1, T_2$ | 物理耦合连接拓扑 |
|---|---|---|---|---|
| 超导约瑟夫森结 | 非线性谐振电路，约 15 mK 极低温 | 20 ns 至 80 ns | 100 us 至 500 us | 二维网格或重六角近邻连接 |
| 囚禁离子 | 真空电磁阱离子能级，室温或 4 K | 10 us 至 200 us | 1 s 至 100 s | 单离子链共享声子全连接 |
| 中性原子光镊 | 光镊冷原子里德堡态，室温真空 | 0.2 us 至 1 us | 1 s 至 10 s | 二维阵列且支持光镊动态重连 |

物理量子芯片须在环境隔绝抗退相干与强耦合快速门操控之间权衡，门耗时与相干寿命之比连同芯片耦合拓扑共同界定了裸物理线路的可执行深度。

## 近邻拓扑 SWAP 路由编译与二维表面码阈值

![](fig/compile_qec_threshold.svg){width=55%}

近邻芯片执行跨距双比特门须插入展开为 3 个物理 CNOT 的 SWAP 门并加速保真度衰减；二维表面码以奇偶伴随式测量不坍缩纠错，在 1% 阈值以下单个长寿命逻辑比特需上千物理比特。

## 受限线性链路的 SWAP 路由物理门膨胀模拟

::: {.并排 left=58%}
```python
def route_cnots_on_linear_chain(
    n_qubits: int, cnot_pairs: list[tuple[int, int]]
) -> dict[str, int]:
    """将逻辑双比特 CNOT 序列编译路由到一维近邻物理链路，统计插入的 SWAP 与物理 CNOT 总数。"""
    log_to_phys = list(range(n_qubits))
    phys_to_log = list(range(n_qubits))
    inserted_swaps = 0
    physical_cnots = 0
    for log_c, log_t in cnot_pairs:
        while abs(log_to_phys[log_c] - log_to_phys[log_t]) > 1:
            p_c = log_to_phys[log_c]
            p_next = p_c + 1 if log_to_phys[log_t] > p_c else p_c - 1
            other_log = phys_to_log[p_next]
            phys_to_log[p_c], phys_to_log[p_next] = other_log, log_c
            log_to_phys[log_c], log_to_phys[other_log] = p_next, p_c
            inserted_swaps += 1
            physical_cnots += 3
        physical_cnots += 1
    return {"inserted_swaps": inserted_swaps, "physical_cnots": physical_cnots}
```

在 5 比特一维近邻链上执行两次跨距逻辑双比特门，须插入 6 个 SWAP 令物理 CNOT 由 2 增至 20 个，保真度由 97.82% 跌至 86.74%。
:::

## 参数化量子线路与混合变分优化闭环
<!-- 大纲 参数化线路与参数移位求导 -->

![](fig/pqc_vqa_loop.svg){width=55%}

NISQ 时代由浅层参数化线路前向采样配合经典优化器构成 VQE、QAOA 与 VQC 混合闭环；角度编码深度仅 $O(1)$，压缩 $2^n$ 维向量的振幅编码态制备深度高达 $\Theta(2^n)$。

## 参数移位求导法则与微小步长有限差分对比

![](fig/param_shift_vs_fd.svg){width=55%}

测量中间态即坍缩且不可克隆，实机无法照搬经典反向传播；微小步长有限差分则剧烈放大散粒噪声，参数移位法则利用一阶正余弦谐波宏观平移 $\pm \pi / 2$ 精确求导。

## 参数移位解析梯度与采样吞吐核算

::: {.并排 left=58%}
```python
def parameter_shift_gradients(
    cost_fn: Callable[[list[float]], float], weights: list[float], shift: float = math.pi / 2.0
) -> list[float]:
    """利用参数移位求导法则通过正负平移 pi/2 两次前向求值计算精确解析梯度。"""
    grads: list[float] = []
    for k in range(len(weights)):
        w_plus, w_minus = list(weights), list(weights)
        w_plus[k] += shift
        w_minus[k] -= shift
        grads.append(0.5 * (cost_fn(w_plus) - cost_fn(w_minus)))
    return grads
```

宏观半差使单梯度分量标准差收窄至 $1/\sqrt{2 N_{\text{shots}}}$ 且无截断误差，在异或分类任务上 60 步即收敛至 100% 准确率；但每步需串行提交 $2 P$ 条线路共 $2 P N_{\text{shots}}$ 次采样。
:::

## 贫瘠高原梯度衰减与表达力-可训练性权衡
<!-- 大纲 贫瘠高原与 NISQ 误差缓解 -->

![](fig/barren_plateau_tradeoff.svg){width=55%}

无结构深层拟设、全局损失与退极化噪声令梯度方差呈 $O(2^{-n})$ 坍塌并跌入散粒噪声底板；采用局部可观测量与对称性浅层拟设可恢复可训练性，但须权衡经典张量网络可模拟边界。

## NISQ 退极化噪声酉门折叠与零噪声外推

![](fig/nisq_noise_zne.svg){width=55%}

零噪声外推免额外物理比特，借奇数次酉门折叠 $U(U^\dagger U)^m$ 将退极化噪声放大 1、3、5 倍实测期望值，再经拉格朗日理查森多项式外推回零噪声极限消去低阶系统偏差。

## 拉格朗日理查森零噪声外推与优势边界

::: {.并排 left=58%}
```python
def zne_richardson_extrapolate(
    noisy_eval_fn: Callable[[int], float], fold_factors: tuple[int, ...] = (1, 3, 5)
) -> tuple[float, float]:
    """按门折叠倍数采集含噪期望值，用拉格朗日理查森多项式外推零噪声极限及方差放大倍数。"""
    est, var_amp = 0.0, 0.0
    for i, lam_i in enumerate(fold_factors):
        weight = 1.0
        for j, lam_j in enumerate(fold_factors):
            if i != j:
                weight *= (0.0 - lam_j) / (lam_i - lam_j)
        est += weight * noisy_eval_fn(lam_i)
        var_amp += weight * weight
    return est, var_amp
```

三节点理查森外推可将 4 门退极化偏差压低 70 倍，但正负权重令方差放大 5.22 倍、总采样增 10 至 15 倍且深线路呈指数增长；量子学习真实优势聚焦于量子原生数据相干处理与容错物理化学模拟。
:::
