"""5.2.3 Roofline 模型与负载核算配套定量计算模块。"""
from __future__ import annotations

import math


def roofline_bound(work_flops: float, traffic_bytes: float,
                   peak_gflops: float, peak_bw_gbps: float) -> dict[str, float | str]:
    """计算给定工作量与实际访存字节下的计算强度、平衡点与经典屋顶线吞吐上界。"""
    intensity = work_flops / traffic_bytes
    ridge_point = peak_gflops / peak_bw_gbps
    attainable = min(peak_gflops, intensity * peak_bw_gbps)
    regime = "memory_bound" if intensity < ridge_point else "compute_bound"
    return {"intensity": intensity, "ridge_point": ridge_point,
            "attainable_gflops": attainable,
            "peak_fraction": attainable / peak_gflops, "regime": regime}


def hierarchical_roofline(
    work_flops: float, level_bytes: dict[str, float],
    level_bw_gbps: dict[str, float], compute_ceilings_gflops: dict[str, float],
) -> dict[str, float | str | dict[str, float]]:
    """在多级存储带宽与多层算力天花板叠加下定位最紧性能上界与瓶颈层级。"""
    candidates: dict[str, float] = {}
    intensities: dict[str, float] = {}
    for lvl, q_bytes in level_bytes.items():
        intensities[lvl] = work_flops / q_bytes
        candidates[f"bw_{lvl}"] = intensities[lvl] * level_bw_gbps[lvl]
    for cname, c_peak in compute_ceilings_gflops.items():
        candidates[f"compute_{cname}"] = c_peak
    bottleneck = min(candidates, key=lambda k: candidates[k])
    return {"bottleneck": bottleneck, "attainable_gflops": candidates[bottleneck],
            "intensities": intensities, "ceilings_gflops": candidates}


def min_gemm_tile_size(peak_gflops: float, peak_bw_gbps: float,
                       elem_bytes: int, num_tiles: int = 3) -> dict[str, float]:
    """推导固定输出块的分块矩阵乘越过硬件平衡点所需的最小块宽与片上驻留容量。"""
    ridge_point = peak_gflops / peak_bw_gbps
    b_min = math.ceil(elem_bytes * ridge_point)
    sram_bytes = float(num_tiles * elem_bytes * b_min * b_min)
    return {"ridge_point": ridge_point, "b_min": float(b_min), "sram_bytes": sram_bytes}


def transformer_accounting(
    n_layers: int, d_model: int, d_ff: int, vocab_size: int,
    batch_size: int, seq_len: int, ffn_matrices: int = 3,
    kv_group_ratio: float = 1.0, causal_half: bool = False, weight_bytes: int = 2,
) -> dict[str, float]:
    """核算稠密解码器模型的参数量、单步前反向浮点运算量、混合精度静态显存与预填充强度。"""
    attn_params = (2.0 + 2.0 * kv_group_ratio) * d_model * d_model
    non_emb_params = n_layers * (attn_params + float(ffn_matrices * d_model * d_ff))
    total_params = non_emb_params + float(vocab_size * d_model)
    tokens = float(batch_size * seq_len)
    fwd_linear = 2.0 * total_params * tokens
    fwd_attn = (2.0 if causal_half else 4.0) * n_layers * batch_size * (seq_len ** 2) * d_model
    fwd_total = fwd_linear + fwd_attn
    prefill_bytes = weight_bytes * (total_params + 2.0 * tokens * d_model)
    return {"non_emb_params": non_emb_params, "total_params": total_params,
            "fwd_linear_flops": fwd_linear, "fwd_attn_flops": fwd_attn,
            "train_model_flops": 3.0 * fwd_total, "train_recompute_flops": 4.0 * fwd_total,
            "state_mem_bytes": 16.0 * total_params,
            "prefill_intensity": fwd_total / prefill_bytes}


def decode_step_intensity(
    n_layers: int, d_model: int, d_ff: int, vocab_size: int,
    batch_size: int, context_len: int, ffn_matrices: int = 3,
    kv_group_ratio: float = 1.0, weight_bytes: int = 2,
) -> dict[str, float]:
    """核算自回归逐词元解码单步的权重访存、键值缓存访存及各子模块计算强度。"""
    attn_params = (2.0 + 2.0 * kv_group_ratio) * d_model * d_model
    total_params = n_layers * (attn_params + float(ffn_matrices * d_model * d_ff)) + vocab_size * d_model
    linear_flops = 2.0 * total_params * batch_size
    attn_flops = 4.0 * n_layers * batch_size * context_len * d_model
    weight_traffic = float(weight_bytes * total_params)
    kv_traffic = 2.0 * n_layers * batch_size * context_len * (d_model * kv_group_ratio) * weight_bytes
    return {"kv_cache_bytes": kv_traffic,
            "linear_intensity": linear_flops / weight_traffic,
            "kv_attn_intensity": attn_flops / kv_traffic,
            "total_intensity": (linear_flops + attn_flops) / (weight_traffic + kv_traffic)}


def training_cost_accounting(
    total_params: float, total_tokens: float, step_tokens: int, step_time_s: float,
    num_gpus: int, peak_tflops: float = 989.0, recompute_ratio: float = 4.0 / 3.0,
    it_kw_per_gpu: float = 1.05, pue: float = 1.25, usd_per_gpu_h: float = 2.50,
) -> dict[str, float]:
    """由单步实测耗时与集群规模核算 MFU、HFU、总卡时、训练天数、机房总电耗与租赁成本。"""
    per_gpu_tflops = (6.0 * total_params * step_tokens / step_time_s) / (num_gpus * 1e12)
    mfu = per_gpu_tflops / peak_tflops
    total_flops = 6.0 * total_params * total_tokens
    gpu_hours = total_flops / (per_gpu_tflops * 1e12 * 3600.0)
    return {"per_gpu_tflops": per_gpu_tflops, "mfu": mfu, "hfu": mfu * recompute_ratio,
            "total_flops": total_flops, "gpu_hours": gpu_hours,
            "wall_days": gpu_hours / (num_gpus * 24.0),
            "energy_mwh": (gpu_hours * it_kw_per_gpu * pue) / 1000.0,
            "rental_usd": gpu_hours * usd_per_gpu_h}
