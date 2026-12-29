"""三维混合并行进程组构造与千卡配置定量评估搜索器（仅依赖 Python 3 标准库）。"""

from dataclasses import dataclass
from typing import Dict, List, Tuple


def build_3d_process_groups(
    dp: int, pp: int, tp: int
) -> Tuple[Dict[int, Tuple[int, int, int]], Dict[int, Dict[str, List[int]]]]:
    """按行主序 rank = d*(pp*tp) + p*tp + t 构造正交的三维通信进程组。"""
    coord_of: Dict[int, Tuple[int, int, int]] = {}
    groups_of: Dict[int, Dict[str, List[int]]] = {}
    for d in range(dp):
        for p in range(pp):
            for t in range(tp):
                rank = d * (pp * tp) + p * tp + t
                coord_of[rank] = (d, p, t)
                groups_of[rank] = {
                    "tp": [d * (pp * tp) + p * tp + x for x in range(tp)],
                    "pp": [d * (pp * tp) + y * tp + t for y in range(pp)],
                    "dp": [z * (pp * tp) + p * tp + t for z in range(dp)],
                }
    return coord_of, groups_of


@dataclass(frozen=True)
class ClusterSpec:
    num_gpus: int = 1024
    gpus_per_node: int = 8
    hbm_gb: float = 80.0
    peak_tflops: float = 989.0
    intra_bw_gbs: float = 450.0   # 节点内 NVSwitch 单向带宽 (GB/s)
    inter_bw_gbs: float = 50.0    # 跨节点 RDMA 单向带宽 (GB/s)
    kernel_eff: float = 0.55


@dataclass(frozen=True)
class ModelSpec:
    params_b: float = 300.0
    num_layers: int = 96
    hidden_size: int = 14336
    num_heads: int = 112
    seq_len: int = 4096
    global_batch_seqs: int = 1024


@dataclass(frozen=True)
class ParallelConfig:
    tp: int
    pp: int
    dp: int
    micro_batch: int = 1
    virtual_stages: int = 1
    zero_stage: int = 1
    selective_recompute: bool = True


def comm_compute_ratios(
    cfg: ParallelConfig, model: ModelSpec, cluster: ClusterSpec
) -> Dict[str, float]:
    """计算四个并行维度的通信与计算时间比值（基于硬件算力带宽比 rho）。"""
    tp_bw = (
        cluster.intra_bw_gbs
        if cfg.tp <= cluster.gpus_per_node
        else cluster.inter_bw_gbs
    )
    dp_bw = (
        cluster.intra_bw_gbs
        if cfg.tp * cfg.pp * cfg.dp <= cluster.gpus_per_node
        else cluster.inter_bw_gbs
    )
    pp_bw = (
        cluster.intra_bw_gbs
        if cfg.tp * cfg.pp <= cluster.gpus_per_node
        else cluster.inter_bw_gbs
    )

    rho_tp = (cluster.peak_tflops * 1e12) / (tp_bw * 1e9)
    rho_pp = (cluster.peak_tflops * 1e12) / (pp_bw * 1e9)
    rho_dp = (cluster.peak_tflops * 1e12) / (dp_bw * 1e9)

    m = model.global_batch_seqs // (cfg.dp * cfg.micro_batch)
    tokens_per_step = m * cfg.micro_batch * model.seq_len
    tokens_per_micro = cfg.micro_batch * model.seq_len
    layers_per_stage = model.num_layers / cfg.pp

    tp_ratio = ((cfg.tp - 1) / (2.0 * model.hidden_size)) * rho_tp
    pp_ratio = (
        0.0
        if cfg.pp == 1
        else rho_pp / (32.0 * model.hidden_size * layers_per_stage)
    )
    dp_scale = 0.0 if cfg.dp == 1 else (1.0 - 1.0 / cfg.dp)

    if cfg.zero_stage <= 2:
        # ZeRO-2 在每个微批次都要做梯度归约散射，微批次数 m 越大越难完全隐藏
        step_factor = 1.0 if cfg.zero_stage <= 1 else min(float(m), 3.0)
        dp_ratio = dp_scale * (rho_dp / tokens_per_step) * step_factor
    else:
        # ZeRO-3 与多微批次流水线叠加时，若不跨微批次驻留参数，每个微批次重复全收集
        repeat = float(m) if cfg.pp > 1 else 1.0
        dp_ratio = dp_scale * (rho_dp / (2.0 * tokens_per_micro)) * repeat

    return {"tp": tp_ratio, "pp": pp_ratio, "dp": dp_ratio}


def evaluate_config(
    cfg: ParallelConfig, model: ModelSpec, cluster: ClusterSpec
) -> Dict[str, float]:
    """评估单卡峰值显存、流水线气泡率、暴露通信开销与预估 MFU。"""
    assert cfg.tp * cfg.pp * cfg.dp == cluster.num_gpus
    if model.global_batch_seqs % (cfg.dp * cfg.micro_batch) != 0:
        return {"fits": 0.0, "mem_gb": 1e9, "bubble": 1.0, "mfu": 0.0}

    m = model.global_batch_seqs // (cfg.dp * cfg.micro_batch)
    params_per_shard_b = model.params_b / (cfg.tp * cfg.pp)
    if cfg.zero_stage == 0:
        state_gb = params_per_shard_b * 18.0
    elif cfg.zero_stage == 1:
        # Megatron 分布式优化器：2B 权重 + 4B FP32 梯度累加缓冲常驻，12B 优化器状态按 DP 切分
        state_gb = params_per_shard_b * (6.0 + 12.0 / cfg.dp)
    elif cfg.zero_stage == 2:
        state_gb = params_per_shard_b * (2.0 + 16.0 / cfg.dp)
    else:
        state_gb = params_per_shard_b * (18.0 / cfg.dp)

    # Megatron-LM 激活显存公式（含序列并行按 1/tp 切分；选择性重计算消除 5*a*s/h 项）
    s, h, a, b = model.seq_len, model.hidden_size, model.num_heads, cfg.micro_batch
    act_coef = 34.0 if cfg.selective_recompute else (34.0 + 5.0 * a * s / h)
    layer_act_gb = (b * s * h * act_coef) / (cfg.tp * 1e9)
    interleave_mem_factor = (
        1.0 + (cfg.pp - 1) / (cfg.pp * cfg.virtual_stages)
        if (cfg.pp > 1 and cfg.virtual_stages > 1)
        else 1.0
    )
    in_flight = min(m, cfg.pp) * interleave_mem_factor
    layers_per_stage = model.num_layers / cfg.pp
    act_gb = layer_act_gb * layers_per_stage * in_flight
    total_mem_gb = state_gb + act_gb

    # 预留 15% 显存（80 GB 卡预留 12 GB）给通信分桶、cuBLAS 工作区与分配器碎片
    if total_mem_gb > cluster.hbm_gb * 0.85:
        return {"fits": 0.0, "mem_gb": total_mem_gb, "bubble": 1.0, "mfu": 0.0}

    bubble = 0.0 if cfg.pp == 1 else (cfg.pp - 1) / (m * cfg.virtual_stages)
    ratios = comm_compute_ratios(cfg, model, cluster)

    # 机内 TP+SP 分块流水可隐藏约 85% 通信，超出 1.0 的部分与跨机延迟则直接暴露
    if cfg.tp <= cluster.gpus_per_node:
        exposed_tp = 0.15 * min(ratios["tp"], 1.0) + max(0.0, ratios["tp"] - 1.0)
    else:
        exposed_tp = 0.90 * ratios["tp"]
    exposed_pp = max(0.0, ratios["pp"] - 0.02)
    exposed_dp = max(0.0, ratios["dp"] - 0.85)
    recompute_overhead = 0.04 if cfg.selective_recompute else 0.0

    eff_kernel = cluster.kernel_eff + (0.03 if cfg.micro_batch >= 2 else 0.0)
    step_time_norm = (
        1.0 + recompute_overhead + bubble + exposed_tp + exposed_pp + exposed_dp
    )
    mfu = eff_kernel / step_time_norm
    return {
        "fits": 1.0,
        "mem_gb": round(total_mem_gb, 2),
        "bubble": round(bubble, 4),
        "tp_ratio": round(ratios["tp"], 4),
        "dp_ratio": round(ratios["dp"], 4),
        "mfu": round(mfu, 4),
    }


def search_optimal_configs(
    model: ModelSpec, cluster: ClusterSpec, top_k: int = 5
) -> List[Tuple[ParallelConfig, Dict[str, float]]]:
    """枚举满足总卡数乘积约束的候选配置，按预估 MFU 降序返回最优方案。"""
    candidates: List[Tuple[ParallelConfig, Dict[str, float]]] = []
    powers = [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024]
    for tp in [x for x in powers if x <= 16]:
        for pp in [x for x in powers if x <= 32]:
            if cluster.num_gpus % (tp * pp) != 0:
                continue
            if model.num_layers % pp != 0:
                continue
            dp = cluster.num_gpus // (tp * pp)
            for mb in (1, 2):
                for v in (1, 2):
                    if v > 1 and (pp == 1 or (model.num_layers // pp) % v != 0):
                        continue
                    for zero in (1, 3):
                        cfg = ParallelConfig(
                            tp=tp,
                            pp=pp,
                            dp=dp,
                            micro_batch=mb,
                            virtual_stages=v,
                            zero_stage=zero,
                            selective_recompute=True,
                        )
                        metrics = evaluate_config(cfg, model, cluster)
                        if metrics["fits"] > 0:
                            candidates.append((cfg, metrics))
    candidates.sort(key=lambda item: item[1]["mfu"], reverse=True)
    return candidates[:top_k]
