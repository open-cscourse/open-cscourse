"""大模型训练显存优化核心机制仿真与定量核算（纯 Python 3 标准库实现）。"""

from dataclasses import dataclass
import math
import struct


@dataclass(frozen=True)
class TransformerSpec:
    layers: int
    hidden: int
    heads: int
    vocab: int


def count_parameters(spec: TransformerSpec) -> int:
    """核算标准 Transformer 参数量：词嵌入 + L 层块（QKV、输出投影、两层 FFN、两个 LN）+ 末尾 LN。"""
    per_layer = 12 * (spec.hidden ** 2) + 13 * spec.hidden
    return spec.vocab * spec.hidden + spec.layers * per_layer + 2 * spec.hidden


def estimate_activation_bytes(
    spec: TransformerSpec,
    seq_len: int,
    micro_batch: int,
    mode: str = "none",
) -> tuple[int, float]:
    """返回激活显存字节数与相对单步训练（1 前向 + 2 反向）的额外浮点计算比例。"""
    s, b, h, a, layers = seq_len, micro_batch, spec.hidden, spec.heads, spec.layers
    linear_term = 34 * s * b * h
    attn_term = 5 * a * (s ** 2) * b
    layer_full = linear_term + attn_term

    # 单层前向主要浮点运算量：线性投影 24*b*s*h^2，自注意力核心 4*b*s^2*h
    fwd_flops = 24 * b * s * (h ** 2) + 4 * b * (s ** 2) * h
    step_flops = 3.0 * fwd_flops

    if mode == "none":
        return layers * layer_full, 0.0
    if mode == "selective":
        # 丢弃 5*a*s^2*b 注意力中间项，反向时仅重算 QK^T 与 PV 两次批量矩阵乘
        extra_ratio = (4 * b * (s ** 2) * h) / step_flops
        return layers * linear_term, extra_ratio
    if mode == "full":
        # 每层边界仅存 2*s*b*h 半精度输入，反向时单层工作区搭配注意力核心在线重算
        boundary_checkpoints = layers * (2 * s * b * h)
        working_layer = linear_term
        extra_ratio = fwd_flops / step_flops
        return boundary_checkpoints + working_layer, extra_ratio
    raise ValueError(f"未知重计算模式: {mode}")


def zero_resident_bytes(num_params: int, dp_degree: int, stage: int) -> float:
    """核算混合精度 AdamW（2B 参数 + 2B 梯度 + 12B 优化器状态）在各阶段的每卡常驻字节数。"""
    if stage == 0:
        return 16.0 * num_params
    if stage == 1:
        return 4.0 * num_params + (12.0 * num_params) / dp_degree
    if stage == 2:
        return 2.0 * num_params + (14.0 * num_params) / dp_degree
    if stage == 3:
        return (16.0 * num_params) / dp_degree
    raise ValueError(f"未知 ZeRO 阶段: {stage}")


def bf16_round(val: float) -> float:
    """按 IEEE 754 最近偶数舍入规则将 Python 浮点数截断为 BF16（1 符号 + 8 指数 + 7 尾数）。"""
    bits = struct.unpack(">I", struct.pack(">f", float(val)))[0]
    lsb = (bits >> 16) & 1
    rounding_bias = 0x7FFF + lsb
    bf16_bits = (bits + rounding_bias) & 0xFFFF0000
    return struct.unpack(">f", struct.pack(">I", bf16_bits))[0]


def fp16_round(val: float) -> float:
    """使用标准库半精度格式打包模拟 FP16 舍入、下溢与上溢。"""
    try:
        return struct.unpack("<e", struct.pack("<e", float(val)))[0]
    except OverflowError:
        return math.copysign(math.inf, val)


def simulate_master_weight_updates(
    init_w: float,
    lr: float,
    grad: float,
    steps: int,
) -> tuple[float, float]:
    """对比纯 BF16 原地更新与保留 FP32 主权重副本更新在微小步长下的数值轨迹。"""
    w_pure_bf16 = bf16_round(init_w)
    w_master_fp32 = float(init_w)

    for _ in range(steps):
        g_bf16 = bf16_round(grad)
        w_pure_bf16 = bf16_round(w_pure_bf16 - lr * g_bf16)
        w_master_fp32 = w_master_fp32 - lr * float(g_bf16)

    return w_pure_bf16, bf16_round(w_master_fp32)


class DynamicLossScaler:
    """FP16 动态损失缩放状态机：检测溢出自动跳过更新并退避，连续稳定后倍增缩放因子。"""

    def __init__(self, init_scale: float = 65536.0, growth_interval: int = 2000) -> None:
        self.scale = init_scale
        self.growth_interval = growth_interval
        self.clean_steps = 0

    def step_with_fp16_grad(self, w_master: float, raw_grad: float, lr: float) -> tuple[float, bool]:
        scaled_grad_fp16 = fp16_round(raw_grad * self.scale)
        if not math.isfinite(scaled_grad_fp16):
            self.scale = max(1.0, self.scale * 0.5)
            self.clean_steps = 0
            return w_master, False

        unscaled_grad_fp32 = float(scaled_grad_fp16) / self.scale
        new_w = w_master - lr * unscaled_grad_fp32
        self.clean_steps += 1
        if self.clean_steps >= self.growth_interval:
            self.scale *= 2.0
            self.clean_steps = 0
        return new_w, True


def quantize_e4m3_value(val: float) -> float:
    """将已缩放到 [-448, 448] 区间的实数映射到 FP8 E4M3（偏置 7，3 位尾数）最近可表示值。"""
    if val == 0.0:
        return 0.0
    sign = -1.0 if val < 0.0 else 1.0
    ax = min(abs(val), 448.0)
    # 次正规数区间：最小步长 2^-9 = 1/512
    min_normal = 2.0 ** -6
    if ax < min_normal:
        sub = round(ax * 512.0) / 512.0
        return sign * sub
    exp = math.floor(math.log2(ax))
    exp = max(-6, min(8, exp))
    unit = (2.0 ** exp) / 8.0
    q = round(ax / unit) * unit
    return sign * min(q, 448.0)


def fp8_quant_dequant_rmse(values: list[float], block_size: int) -> float:
    """对比整张量缩放（block_size=len(values)）与分块细粒度缩放（如 1x128）的均方根误差。"""
    n = len(values)
    sq_err = 0.0
    for start in range(0, n, block_size):
        tile = values[start : start + block_size]
        amax = max((abs(x) for x in tile), default=0.0)
        scale = (amax / 448.0) if amax > 0.0 else 1.0
        for x in tile:
            q = quantize_e4m3_value(x / scale)
            recon = q * scale
            sq_err += (x - recon) ** 2
    return math.sqrt(sq_err / n)


@dataclass
class ZeroSimStats:
    updated_weights: list[list[float]]
    resident_bytes_per_rank: int
    peak_extra_bytes_per_rank: int
    comm_elements_per_rank: float


def simulate_zero_step(
    layer_weights: list[list[float]],
    rank_inputs: list[list[float]],
    dp_degree: int,
    stage: int,
    lr: float = 1e-2,
) -> ZeroSimStats:
    """在 P 个数据并行进程上仿真单步前反向与 AdamW 首步更新，统计常驻字节与集合通信元素量。"""
    num_layers = len(layer_weights)
    layer_size = len(layer_weights[0])
    assert layer_size % dp_degree == 0
    shard_len = layer_size // dp_degree
    total_params = num_layers * layer_size

    # 初始化各进程状态：混合精度计算用 BF16，主权重与一阶矩、二阶矩用 FP32
    comm_elems = 0.0
    ring_factor = (dp_degree - 1) / dp_degree

    # 前向与反向：各进程对自己微批输入 x_r 计算各层本地梯度 g_{r, l}[i] = bf16(w_l[i]) * x_r[l]
    bf16_layers = [[bf16_round(w) for w in layer] for layer in layer_weights]
    if stage == 3:
        # 前向每层按需全收集完整半精度参数，用完即弃
        comm_elems += num_layers * layer_size * ring_factor

    local_grads = []
    for r in range(dp_degree):
        grads_r = []
        for l_idx in range(num_layers):
            x_val = bf16_round(rank_inputs[r][l_idx])
            grads_r.append([bf16_round(w * x_val) for w in bf16_layers[l_idx]])
        local_grads.append(grads_r)

    if stage == 3:
        # 反向每层再次全收集半精度参数以计算激活梯度与权重梯度
        comm_elems += num_layers * layer_size * ring_factor

    # 梯度同步与优化器更新（此处取 beta1=0.9, beta2=0.999, eps=1e-8 的首步偏差校正更新）
    beta1, beta2, eps = 0.9, 0.999, 1e-8
    updated = [[0.0] * layer_size for _ in range(num_layers)]

    if stage == 0:
        # DDP：全归约梯度（等价于归约散播 + 全收集，通信量 2 * (P-1)/P * N）
        comm_elems += 2.0 * total_params * ring_factor
        resident = 16 * total_params
        peak_extra = 0
    elif stage == 1:
        # ZeRO-1：梯度归约散播（N * (P-1)/P）+ 更新后半精度参数全收集（N * (P-1)/P）
        comm_elems += 2.0 * total_params * ring_factor
        resident = 4 * total_params + (12 * total_params) // dp_degree
        peak_extra = 0
    elif stage == 2:
        # ZeRO-2：逐层归约散播梯度并即刻释放非本地梯度分片 + 更新后参数全收集
        comm_elems += 2.0 * total_params * ring_factor
        resident = 2 * total_params + (14 * total_params) // dp_degree
        peak_extra = 2 * layer_size
    elif stage == 3:
        # ZeRO-3：反向逐层归约散播梯度，本地直接更新参数分片，无需步末参数全收集
        comm_elems += total_params * ring_factor
        resident = (16 * total_params) // dp_degree
        peak_extra = 2 * layer_size
    else:
        raise ValueError(f"未知阶段: {stage}")

    # 归约平均梯度并在负责人进程（DDP 为全体进程）执行完全一致的 FP32 主权重 AdamW 更新
    for l_idx in range(num_layers):
        for owner in range(dp_degree):
            s_beg = owner * shard_len
            s_end = s_beg + shard_len
            for idx in range(s_beg, s_end):
                avg_g = sum(float(local_grads[r][l_idx][idx]) for r in range(dp_degree)) / dp_degree
                m = (1.0 - beta1) * avg_g
                v = (1.0 - beta2) * (avg_g ** 2)
                m_hat = m / (1.0 - beta1)
                v_hat = v / (1.0 - beta2)
                w_fp32 = float(layer_weights[l_idx][idx]) - lr * (m_hat / (math.sqrt(v_hat) + eps))
                updated[l_idx][idx] = bf16_round(w_fp32)

    return ZeroSimStats(
        updated_weights=updated,
        resident_bytes_per_rank=resident,
        peak_extra_bytes_per_rank=peak_extra,
        comm_elements_per_rank=comm_elems,
    )
