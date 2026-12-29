# 量子计算

## 底层计算模型替换后的全栈重写脉络

<!-- 大纲 量子比特与量子门 -->

![](fig/roadmap.svg){width=74%}

将物理器件与计算模型整体替换为量子叠加与多体纠缠后，从可逆酉逻辑门、受限拓扑编译与表面码容错，到参数移位求导与噪声缓解都必须自底向上从头改写。

## 布洛赫球面叠加、贝尔纠缠与振幅干涉

![](fig/qubit_interference.svg){width=73%}

$n$ 个量子比特经张量积构成 $2^n$ 维复状态空间；单次玻恩测量仅随机坍缩输出一个结果，量子加速全凭可逆酉变换令错误路径反相相消抵消、目标路径同相相长放大。

## Grover 振幅干涉放大与里程碑算法边界

<!-- 大纲 量子线路与量子硬件 -->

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

无结构搜索经相位翻转与均值扩散反射仅具 $\Theta(\sqrt{N})$ 二次加速，对称密钥加倍至 `AES-256` 即可抵御；Shor 算法则借模幂周期与量子傅里叶变换动摇经典数论公钥根基。

## 主流物理量子硬件平台路线折中对比

| 物理硬件路线 | 信息载体与工作温区 | 单双比特门耗时 | 相干时间 $T_1, T_2$ | 芯片内物理连接拓扑 |
|---|---|---|---|---|
| 超导约瑟夫森结 | 非线性谐振电路，约 `15 mK` 极低温 | `20 ns` 至 `80 ns` | `100 us` 至 `500 us` | 二维网格或重六角近邻固定连接 |
| 囚禁离子 | 真空电磁阱离子能级，室温或 `4 K` | `10 us` 至 `200 us` | `1 s` 至 `100 s` | 单离子链内共享声子模式全连接 |
| 中性原子光镊 | 激光光镊冷原子里德堡态，室温真空 | `0.2 us` 至 `1 us` | `1 s` 至 `10 s` | 二维大阵列且支持光镊动态重连 |

物理量子芯片须在环境隔绝抗退相干与强耦合快速门操控之间权衡，门耗时与相干寿命之比连同芯片耦合拓扑共同决定了裸物理线路的有效可执行深度。

## 受限耦合拓扑 SWAP 路由与表面码纠错开销

![](fig/compile_qec.svg){width=73%}

近邻耦合芯片执行跨距双比特门须插入展开为 3 个物理 `CNOT` 的 `SWAP` 门并累乘门错误；平面表面码通过伴随式奇偶测量纠错，在 $1\%$ 阈值下单个容错逻辑比特需数百至上千物理比特。

## 经典-量子混合变分神经网络与特征编码瓶颈

<!-- 大纲 量子机器学习基础 -->

![](fig/pqc_param_shift.svg){width=73%}

NISQ 变分算法由浅层量子线路前向采样配合经典优化器构成闭环；角度编码深度仅 $O(1)$，而压缩 $2^n$ 维向量的振幅编码一般态制备深度高达 $\Theta(2^n)$，存在输入加载瓶颈。

## 无需观测中间叠加态的参数移位精确求导法则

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

因不可克隆且测量中间态即坍缩，真实量子芯片无法缓存前向中间张量；利用泡利旋转门的一阶谐波性质宏观平移 $\pm \pi / 2$ 采样两次即可获精确梯度，单步共需 $2 P N_{\text{shots}}$ 次采样。

## 贫瘠高原梯度方差衰减与零噪声外推机理

<!-- 大纲 噪声下的量子机器学习 -->

![](fig/barren_zne.svg){width=73%}

随机深层线路、全局损失或退极化噪声会令梯度方差按 $O(2^{-n})$ 坍塌并被散粒统计噪声掩盖，须用浅层局部可观测量与对称性拟设缓解；浅层偏差则可通过门折叠零噪声外推消除。

## 酉门折叠与拉格朗日理查森零噪声外推核算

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

零噪声外推免额外物理比特即可消去低阶门噪声偏差，但拉格朗日正负权重令散粒采样方差放大 $\sum_i w_i^2 > 1$ 且随深度指数增长；量子学习优势聚焦于量子原生态相干处理与结构化核模拟。
