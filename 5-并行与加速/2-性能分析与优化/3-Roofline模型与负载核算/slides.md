# Roofline模型与负载核算

## 本节逻辑脉络与核心问题

<!-- 大纲 计算强度与经典屋顶线模型 -->

![](fig/roadmap.svg){width=74%}

将程序工作量与实际总线访存量同机器的算力与带宽峰值置于统一坐标系，依次建立经典屋顶线、多级分块下界、神经网络负载账本与集群训练成本闭环。

## 双对数屋顶线边界与双平台算子瓶颈对照

![](fig/roofline_dual_platform.svg){width=73%}

平衡点 $I^* = P_{\text{peak}} / B_{\text{peak}}$ 划分斜线带宽受限区与平顶算力受限区；16 核双精度服务器平衡点约 $15.4$，H100 半精度张量核心高达约 $295$。

## 经典屋顶线吞吐上界与瓶颈分类核算

```python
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
```

实测计算强度 $I = W / Q$ 须采用计入缓存缺失与缓存行粒度放大的真实总线字节数 $Q$；向量加法与矩阵向量乘贴合斜线，大尺寸矩阵乘越过平衡点进入平顶区。

## 多级存储层次屋顶线与矩阵分块尺寸下界

<!-- 大纲 分层屋顶线与带宽平衡分块 -->

![](fig/hierarchical_tiling.svg){width=71%}

叠加片上 SRAM、二级缓存、HBM 与 PCIe 斜线可锁定受限存储层级；输出驻留 $b \times b$ 分块需满足 $b_{\min} = \lceil s \cdot I^* \rceil$ 与片上容量 $3 s b_{\min}^2$。

## 多级瓶颈归因与片上最小分块容量计算

::: {.并排 left=54%}
```python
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
```

```python
def min_gemm_tile_size(peak_gflops: float, peak_bw_gbps: float,
                       elem_bytes: int, num_tiles: int = 3) -> dict[str, float]:
    """推导固定输出块的分块矩阵乘越过硬件平衡点所需的最小块宽与片上驻留容量。"""
    ridge_point = peak_gflops / peak_bw_gbps
    b_min = math.ceil(elem_bytes * ridge_point)
    sram_bytes = float(num_tiles * elem_bytes * b_min * b_min)
    return {"ridge_point": ridge_point, "b_min": float(b_min), "sram_bytes": sram_bytes}
```
:::

H100 直跨 HBM 平衡点需 $2.10\text{ MB}$ 超出单核 SRAM，工程上靠片上子块跨过 L2 平衡点并借 $50\text{ MB}$ 共享 L2 跨核复用跨过 HBM 平衡点。

## 稠密解码器单层流向与训推访存模态对比

<!-- 大纲 神经网络参数、运算与访存账本 -->

![](fig/transformer_workload.svg){width=74%}

单层参数约 $12 d^2$，每参数每词元前向 $2$ 次、反向 $4$ 次运算导出 $6 N D$ 训练法则；混合精度状态每参数占 $16\text{ B}$，全量激活重计算实跑约 $8 N D$。

## 自回归预填充算力平顶与解码键值缓存核算

```python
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
```

预填充一次处理 $B S_{\text{prompt}}$ 个词元落入算力平顶区；逐词元解码权重强度降至 $B$，且键值缓存注意力强度恒为 $1 / g\text{ FLOP/B}$，不随批大小增加。

## MFU 与 HFU 口径辨析及集群预训练成本闭环

<!-- 大纲 算力利用率与训练总成本 -->

![](fig/mfu_cost_pipeline.svg){width=75%}

MFU 仅计入算法必需最小运算量，与有效词元吞吐严格正相关；HFU 计入激活重计算额外前向开销，无谓重算会虚高 HFU 却拖慢真实训练速度。

## 端到端算力利用率、总卡时与机房电耗核算

```python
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
```

训练 $700$ 亿参数、$15$ 万亿词元模型在 $40\%$ MFU 下需 $442$ 万卡时（$8192$ 卡跑 $22.5$ 天），提至五成立省 $88.5$ 万卡时。
