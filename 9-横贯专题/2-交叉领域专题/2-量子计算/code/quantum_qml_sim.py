"""9.2.2 量子计算与量子机器学习核心机理教学模拟器（纯 Python 标准库实现）。"""

from __future__ import annotations

import cmath
import math
import random
from typing import Callable

ComplexMatrix2x2 = tuple[tuple[complex, complex], tuple[complex, complex]]

GATE_I: ComplexMatrix2x2 = ((1.0 + 0j, 0.0 + 0j), (0.0 + 0j, 1.0 + 0j))
GATE_X: ComplexMatrix2x2 = ((0.0 + 0j, 1.0 + 0j), (1.0 + 0j, 0.0 + 0j))
GATE_Y: ComplexMatrix2x2 = ((0.0 + 0j, -1.0j), (1.0j, 0.0 + 0j))
GATE_Z: ComplexMatrix2x2 = ((1.0 + 0j, 0.0 + 0j), (0.0 + 0j, -1.0 + 0j))
INV_SQRT2 = 1.0 / math.sqrt(2.0)
GATE_H: ComplexMatrix2x2 = (
    (INV_SQRT2 + 0j, INV_SQRT2 + 0j),
    (INV_SQRT2 + 0j, -INV_SQRT2 + 0j),
)


def rot_y(theta: float) -> ComplexMatrix2x2:
    """构造绕布洛赫球面 Y 轴旋转 theta 弧度的单比特酉矩阵。"""
    c = math.cos(theta / 2.0)
    s = math.sin(theta / 2.0)
    return ((c + 0j, -s + 0j), (s + 0j, c + 0j))


def rot_z(theta: float) -> ComplexMatrix2x2:
    """构造绕布洛赫球面 Z 轴旋转 theta 弧度的单比特酉矩阵。"""
    return ((cmath.exp(-0.5j * theta), 0.0 + 0j), (0.0 + 0j, cmath.exp(0.5j * theta)))


def dagger_2x2(gate: ComplexMatrix2x2) -> ComplexMatrix2x2:
    """求 2x2 单比特门矩阵的共轭转置（厄米伴随），即逆演化门。"""
    return (
        (gate[0][0].conjugate(), gate[1][0].conjugate()),
        (gate[0][1].conjugate(), gate[1][1].conjugate()),
    )


def zero_state(n_qubits: int) -> list[complex]:
    """初始化 n 量子比特全零基态 |0...0> 的 2^n 维复状态向量。"""
    state = [0.0 + 0j] * (1 << n_qubits)
    state[0] = 1.0 + 0j
    return state


def apply_single_qubit_gate(
    state: list[complex], gate: ComplexMatrix2x2, target: int, n_qubits: int
) -> list[complex]:
    """在 2^n 维状态向量的第 target 号量子比特（高位在左，0 起算）上施加单比特酉门。"""
    bit_mask = 1 << (n_qubits - 1 - target)
    out = list(state)
    g00, g01 = gate[0]
    g10, g11 = gate[1]
    for idx in range(1 << n_qubits):
        if (idx & bit_mask) == 0:
            pair = idx | bit_mask
            a0, a1 = state[idx], state[pair]
            out[idx] = g00 * a0 + g01 * a1
            out[pair] = g10 * a0 + g11 * a1
    return out


def apply_cnot(
    state: list[complex], control: int, target: int, n_qubits: int
) -> list[complex]:
    """施加双比特受控非门 CNOT，当控制比特为 1 时翻转目标比特对应的基态振幅。"""
    ctrl_mask = 1 << (n_qubits - 1 - control)
    targ_mask = 1 << (n_qubits - 1 - target)
    out = list(state)
    for idx in range(1 << n_qubits):
        if (idx & ctrl_mask) != 0 and (idx & targ_mask) == 0:
            pair = idx | targ_mask
            out[idx], out[pair] = state[pair], state[idx]
    return out


def make_bell_phi_plus() -> list[complex]:
    """通过 H 门与 CNOT 门制备双比特最大纠缠贝尔态 (|00> + |11>) / sqrt(2)。"""
    state = zero_state(2)
    state = apply_single_qubit_gate(state, GATE_H, 0, 2)
    state = apply_cnot(state, 0, 1, 2)
    return state


def two_qubit_concurrence(state: list[complex]) -> float:
    """计算双比特纯态的纠缠并发度 2*|a00*a11 - a01*a10|，取 0 为可分积态，取 1 为最大纠缠态。"""
    det = state[0] * state[3] - state[1] * state[2]
    return min(1.0, 2.0 * abs(det))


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


def estimate_circuit_fidelity(
    num_1q_gates: int,
    num_2q_gates: int,
    depth_time_us: float,
    t2_coherence_us: float,
    err_1q: float = 2e-4,
    err_2q: float = 5e-3,
) -> float:
    """结合单双比特门错误率与退相干时间 T2 估算未纠错物理量子线路的整体保真度。"""
    gate_survival = ((1.0 - err_1q) ** num_1q_gates) * ((1.0 - err_2q) ** num_2q_gates)
    coherence_survival = math.exp(-depth_time_us / t2_coherence_us)
    return gate_survival * coherence_survival


def expectation_z0(state: list[complex], n_qubits: int) -> float:
    """按玻恩定则计算首量子比特泡利可观测量 Z_0 的精确期望值 <psi|Z_0|psi>。"""
    lead_mask = 1 << (n_qubits - 1)
    exp_val = 0.0
    for idx, amp in enumerate(state):
        prob = abs(amp) ** 2
        exp_val += prob if (idx & lead_mask) == 0 else -prob
    return exp_val


def pqc_expectation_z0(
    features: list[float], weights: list[float], n_qubits: int = 2
) -> float:
    """执行角度特征编码与硬件高效变分纠缠拟设，输出首比特泡利 Z_0 期望值。"""
    state = zero_state(n_qubits)
    for q in range(n_qubits):
        state = apply_single_qubit_gate(state, rot_y(features[q]), q, n_qubits)
    n_layers = len(weights) // (2 * n_qubits)
    idx = 0
    for _ in range(n_layers):
        for q in range(n_qubits):
            state = apply_single_qubit_gate(state, rot_y(weights[idx]), q, n_qubits)
            state = apply_single_qubit_gate(state, rot_z(weights[idx + 1]), q, n_qubits)
            idx += 2
        for q in range(n_qubits - 1):
            state = apply_cnot(state, q, q + 1, n_qubits)
    return expectation_z0(state, n_qubits)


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


def train_xor_vqc(steps: int = 60, lr: float = 0.35, seed: int = 7) -> dict[str, float]:
    """用参数移位精确梯度训练双比特变分量子分类器拟合非线性异或数据集。"""
    rng = random.Random(seed)
    dataset = [
        ([0.0, 0.0], 1.0),
        ([0.0, math.pi], -1.0),
        ([math.pi, 0.0], -1.0),
        ([math.pi, math.pi], 1.0),
    ]
    weights = [rng.uniform(-0.6, 0.6) for _ in range(8)]

    def mse_loss(w: list[float]) -> float:
        return sum((pqc_expectation_z0(x, w, 2) - y) ** 2 for x, y in dataset) / 4.0

    initial_loss = mse_loss(weights)
    for _ in range(steps):
        grads = parameter_shift_gradients(mse_loss, weights)
        weights = [w_k - lr * g_k for w_k, g_k in zip(weights, grads)]
    final_loss = mse_loss(weights)
    correct = sum(
        1 for x, y in dataset if (pqc_expectation_z0(x, weights, 2) >= 0.0) == (y > 0.0)
    )
    return {
        "initial_loss": initial_loss,
        "final_loss": final_loss,
        "accuracy": correct / len(dataset),
    }


def sample_barren_plateau_variance(
    n_qubits: int, n_layers: int, num_trials: int = 80, seed: int = 42
) -> float:
    """在随机初始化深层变分线路与全局投影代价函数下统计首参数偏导数的样本方差。"""
    rng = random.Random(seed + n_qubits * 101)
    n_params = 2 * n_qubits * n_layers

    def global_cost(weights: list[float]) -> float:
        state = zero_state(n_qubits)
        for q in range(n_qubits):
            state = apply_single_qubit_gate(state, rot_y(math.pi / 4.0), q, n_qubits)
        idx = 0
        for _ in range(n_layers):
            for q in range(n_qubits):
                state = apply_single_qubit_gate(state, rot_y(weights[idx]), q, n_qubits)
                state = apply_single_qubit_gate(state, rot_z(weights[idx + 1]), q, n_qubits)
                idx += 2
            for q in range(n_qubits - 1):
                state = apply_cnot(state, q, q + 1, n_qubits)
        return 1.0 - abs(state[0]) ** 2

    partials: list[float] = []
    for _ in range(num_trials):
        w = [rng.uniform(0.0, 2.0 * math.pi) for _ in range(n_params)]
        w_plus = list(w)
        w_minus = list(w)
        w_plus[0] += math.pi / 2.0
        w_minus[0] -= math.pi / 2.0
        partials.append(0.5 * (global_cost(w_plus) - global_cost(w_minus)))
    mean_g = sum(partials) / num_trials
    return sum((g - mean_g) ** 2 for g in partials) / num_trials


def _apply_1q_unitary_rho(
    rho: list[list[complex]], gate: ComplexMatrix2x2
) -> list[list[complex]]:
    """对单比特 2x2 密度矩阵施加酉演化 U * rho * U^dagger。"""
    gd = dagger_2x2(gate)
    tmp = [
        [
            gate[r][0] * rho[0][c] + gate[r][1] * rho[1][c]
            for c in range(2)
        ]
        for r in range(2)
    ]
    return [
        [
            tmp[r][0] * gd[0][c] + tmp[r][1] * gd[1][c]
            for c in range(2)
        ]
        for r in range(2)
    ]


def _apply_1q_depolarizing_rho(
    rho: list[list[complex]], p_depol: float
) -> list[list[complex]]:
    """对单比特密度矩阵施加退极化噪声信道 (1 - p)*rho + p*(I / 2)。"""
    return [
        [
            (1.0 - p_depol) * rho[0][0] + 0.5 * p_depol,
            (1.0 - p_depol) * rho[0][1],
        ],
        [
            (1.0 - p_depol) * rho[1][0],
            (1.0 - p_depol) * rho[1][1] + 0.5 * p_depol,
        ],
    ]


def eval_folded_noisy_circuit(
    angles: list[float], p_depol: float, fold_factor: int = 1
) -> float:
    """用酉门折叠 U -> U*(U^dagger*U)^k 放大门级退极化噪声并返回可观测量 Z 期望值。"""
    if fold_factor < 1 or fold_factor % 2 == 0:
        raise ValueError("fold_factor must be a positive odd integer")
    rho: list[list[complex]] = [[1.0 + 0j, 0.0 + 0j], [0.0 + 0j, 0.0 + 0j]]
    extra_pairs = (fold_factor - 1) // 2
    for theta in angles:
        u = rot_y(theta)
        u_dag = dagger_2x2(u)
        seq = [u]
        for _ in range(extra_pairs):
            seq.extend((u_dag, u))
        for g in seq:
            rho = _apply_1q_unitary_rho(rho, g)
            if p_depol > 0.0:
                rho = _apply_1q_depolarizing_rho(rho, p_depol)
    return (rho[0][0] - rho[1][1]).real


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
