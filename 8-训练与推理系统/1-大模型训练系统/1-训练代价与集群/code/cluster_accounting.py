"""大模型训练代价账本、轨道优化胖树带宽与 NCCL 总线带宽核算器。"""

from dataclasses import dataclass


@dataclass(frozen=True)
class ModelSpec:
    name: str
    params: float          # 非嵌入主干参数量 N
    layers: int            # Transformer 层数 L
    hidden_size: int       # 隐藏维 h
    num_heads: int         # 注意力头数 a


@dataclass(frozen=True)
class ClusterSpec:
    num_nodes: int
    gpus_per_node: int = 8
    peak_tflops: float = 989.0         # H100 SXM BF16 稠密峰值 (TFLOP/s)
    hbm_gb: float = 80.0               # 单卡显存容量 (GB, 10^9 B)
    nvswitch_uni_gbps: float = 450.0   # 节点内单卡单向带宽 (GB/s)
    nic_uni_gbps: float = 50.0         # 跨节点单卡单向带宽 (400 Gb/s = 50 GB/s)
    oversubscription: float = 1.0      # 叶脊超额订阅比 (1.0 表示 1:1 无阻塞)
    pod_nodes: int = 32                # 单个叶交换机轨道单元容纳的节点数
    gpu_tdp_kw: float = 0.7            # 单卡热设计功耗 (kW)
    facility_factor: float = 1.4       # 节点配套硬件与机房 PUE 综合系数


def estimate_memory_gb(
    model: ModelSpec,
    micro_batch: int,
    seq_len: int,
    selective_recompute: bool = False,
) -> dict[str, float]:
    """核算混合精度 AdamW 常驻模型状态 (16N) 与单副本激活显存 (GB, 10^9 B)。"""
    param_gb = model.params * 2.0 / 1e9
    grad_gb = model.params * 2.0 / 1e9
    optimizer_gb = model.params * 12.0 / 1e9
    persistent_gb = param_gb + grad_gb + optimizer_gb

    sbh = seq_len * micro_batch * model.hidden_size
    if selective_recompute:
        per_layer_bytes = 34.0 * sbh
    else:
        attn_term = 5.0 * model.num_heads * seq_len / model.hidden_size
        per_layer_bytes = sbh * (34.0 + attn_term)
    activation_gb = model.layers * per_layer_bytes / 1e9

    return {
        "persistent_gb": persistent_gb,
        "activation_gb": activation_gb,
        "total_gb": persistent_gb + activation_gb,
    }


def estimate_training_budget(
    params: float,
    tokens: float,
    cluster: ClusterSpec,
    mfu: float,
) -> dict[str, float]:
    """基于 6ND 法则与 MFU 核算总浮点运算量、墙钟天数与集群能耗。"""
    total_flops = 6.0 * params * tokens
    eff_gpu_flops = cluster.peak_tflops * 1e12 * mfu
    single_gpu_sec = total_flops / eff_gpu_flops
    gpu_hours = single_gpu_sec / 3600.0
    total_gpus = cluster.num_nodes * cluster.gpus_per_node
    wall_days = gpu_hours / (total_gpus * 24.0)
    energy_mwh = gpu_hours * cluster.gpu_tdp_kw * cluster.facility_factor / 1000.0

    return {
        "total_flops": total_flops,
        "gpu_hours": gpu_hours,
        "single_gpu_years": single_gpu_sec / (365.25 * 86400.0),
        "wall_days": wall_days,
        "energy_mwh": energy_mwh,
    }


def nccl_ring_allreduce_bw(
    size_bytes: int, num_ranks: int, elapsed_sec: float
) -> tuple[float, float]:
    algbw = (size_bytes / 1e9) / elapsed_sec
    busbw = algbw * (2.0 * (num_ranks - 1) / num_ranks)
    return algbw, busbw


def simulate_cluster_allreduce(
    size_bytes: int,
    job_nodes: int,
    cluster: ClusterSpec,
    ranks_per_node: int = 8,
    rail_aligned: bool = True,
) -> dict[str, float]:
    """模拟单机或跨节点轨道优化胖树上的全归约耗时、algbw 与 busbw。"""
    total_ranks = job_nodes * ranks_per_node
    size_gb = size_bytes / 1e9
    ring_factor = 2.0 * (total_ranks - 1) / total_ranks

    if job_nodes == 1:
        eff_intra_bw = cluster.nvswitch_uni_gbps * 0.90
        elapsed_sec = (size_gb * ring_factor) / eff_intra_bw
        algbw, busbw = nccl_ring_allreduce_bw(size_bytes, total_ranks, elapsed_sec)
        return {"elapsed_ms": elapsed_sec * 1e3, "algbw_gbps": algbw, "busbw_gbps": busbw}

    cross_pod = (job_nodes > cluster.pod_nodes) or (not rail_aligned)
    taper = cluster.oversubscription if cross_pod else 1.0
    per_nic_bw = (cluster.nic_uni_gbps * 0.96) / taper

    # 节点内 r 张卡配 r 张独立网卡并行建环时，节点总出口带宽为 r * per_nic_bw
    node_egress_bw = ranks_per_node * per_nic_bw
    intra_limit_bw = cluster.nvswitch_uni_gbps * 0.90 * (ranks_per_node / max(1, ranks_per_node - 1))
    bottleneck_bw = min(node_egress_bw, intra_limit_bw)

    elapsed_sec = (size_gb * ring_factor) / bottleneck_bw
    algbw, busbw = nccl_ring_allreduce_bw(size_bytes, total_ranks, elapsed_sec)
    return {
        "elapsed_ms": elapsed_sec * 1e3,
        "algbw_gbps": algbw,
        "busbw_gbps": busbw,
        "per_nic_gbps": per_nic_bw,
    }
