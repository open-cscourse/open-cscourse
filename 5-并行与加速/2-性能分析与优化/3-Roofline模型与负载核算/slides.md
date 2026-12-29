# Roofline模型与负载核算

## 双对数屋顶线几何边界与平衡拐点

<!-- 大纲 算术强度与经典屋顶线模型 -->

![](fig/roofline_geometry.svg){width=64%}

双对数坐标下的可达吞吐率上界 $P_{\text{att}} \le \min(P_{\text{peak}}, I \times B_{\text{peak}})$ 由斜率为 $1$ 的带宽斜坡与斜率为 $0$ 的算力平顶交汇而成。平衡拐点 $I^* = P_{\text{peak}} / B_{\text{peak}}$ 左侧须缩减访存右移，右侧须开启硬件并行上移。

## 缓存行粒度与写分配引发的总线流量膨胀

![](fig/traffic_inflation.svg){width=64%}

真实硬件按固定缓存行粒度突发传输，写缺失触发的写分配协议会额外回读旧缓存行，将双精度向量加法的单元素流量由 $24\text{ B}$ 放大至 $32\text{ B}$。大步长跨行读取仅消费 $64\text{ B}$ 缓存行中的单个元素，令总线流量膨胀 $8$ 倍并大幅压低实测算术强度。

## 数据复用驱动的算子落点右移与边界对照

![](fig/kernel_migration.svg){width=64%}

向量加法、含列索引间接访存的稀疏矩阵向量乘以及单请求稠密矩阵向量乘缺乏权重复用，长期困在左侧带宽斜坡底部。多列凑批或大尺寸稠密矩阵乘令算术强度随维数 $n$ 增长，跨越 16 核服务器（$I^* \approx 15.4$）与 H100（$I^* \approx 295$）的平衡拐点。

## 经典屋顶线吞吐上界与受限区间定量计算

::: {.并排 left=55%}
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

| 算子与平台 | 强度 $I$ | 屋顶上限 |
| --- | --- | --- |
| CPU 向量加 | $0.042$ | 4.17 GFLOP/s |
| H100 GEMV | $1.00$ | 3.35 TFLOP/s |
| H100 方阵乘 | $1365.3$ | 989 TFLOP/s |

实测剖析须用浮点运算计数值除以内存控制器实测字节数 $Q_{\text{actual}}$。通过分块消除容量缺失可在保持 $W$ 不变时大幅右移算术强度。
:::

## 微架构并行缺失与四级算力子天花板

<!-- 大纲 多层扩展与分层存储平衡分块 -->

![](fig/compute_ceilings.svg){width=64%}

单核单累加器标量循环受 $4$ 拍浮点乘加流水线延迟制约，在 16 核 $3.0\text{ GHz}$ 处理器上最高仅达 1.5 GFLOP/s。依次展开 $8$ 个独立累加器激活 FMA、启用 512 位 SIMD 向量化并扩展至 16 核多线程并行，才能逐级突破内部子天花板释放千倍算力。

## 分层存储多级带宽斜坡与两级嵌套矩阵分块

![](fig/hierarchical_slopes.svg){width=64%}

叠加片上 SRAM、二级缓存、HBM3 显存与 PCIe 总线斜坡后，核函数在各级边界投影为同高度的一串落点 $(I_k, P)$。H100 直跨 HBM3 拐点需 $2.10\text{ MB}$ 超出单核 SRAM，须靠片上子块先跨 L2 拐点、再借 $50\text{ MB}$ 共享 L2 跨核复用输入宏块越过显存拐点。

## 片上分块最小块宽与高速存储容量下界计算

::: {.并排 left=55%}
```python
def min_gemm_tile_size(peak_gflops: float, peak_bw_gbps: float,
                       elem_bytes: int, num_tiles: int = 3) -> dict[str, float]:
    """推导固定输出块的分块矩阵乘越过硬件平衡点所需的最小块宽与片上驻留容量。"""
    ridge_point = peak_gflops / peak_bw_gbps
    b_min = math.ceil(elem_bytes * ridge_point)
    sram_bytes = float(num_tiles * elem_bytes * b_min * b_min)
    return {"ridge_point": ridge_point, "b_min": float(b_min), "sram_bytes": sram_bytes}
```

| 硬件与存储边界 | $b_{\min}$ | 三块容量 $M_{\min}$ |
| --- | --- | --- |
| CPU 跨 DRAM | $123$ | 354.5 KiB（入 L2） |
| H100 直跨 HBM | $591$ | 2.10 MB（超 SRAM） |
| H100 先跨 L2 | $165$ | 159.5 KiB（入 SRAM） |

输出驻留 $b \times b$ 分块矩阵乘的算术强度为 $I(b) = b / s$。驻留三块的最小片上容量 $M_{\min} \approx 3 s^3 (I^*)^2$ 随平衡拐点呈平方律增长。
:::

## 混合精度双重跃迁与训推模态屋顶线分野

<!-- 大纲 神经网络账本与千卡训练成本 -->

![](fig/precision_and_modes.svg){width=64%}

由 FP32 切换至 BF16 既使同维度矩阵算术强度翻倍右移，又借张量核心将峰值算力从 67 TFLOP/s 抬升至 989 TFLOP/s。预填充与训练共享权重复用稳居新算力平顶，而自回归逐词元解码受历史 KV 缓存流量制约长期停留在带宽斜坡上。

## 自回归逐词元解码与键值缓存带宽瓶颈核算

::: {.并排 left=55%}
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

| 解码配置（$S=4096$） | 权重强度 | KV 强度 | 综合强度 |
| --- | --- | --- | --- |
| $B=1$ 标准多头 | $1.0$ | $1.0$ | $1.0$ |
| $B=64$ 标准多头 | $64.0$ | $1.0$ | $6.5$ |
| $B=64$ 八倍 GQA | $64.0$ | $8.0$ | $27.9$ |

增大批大小 $B$ 虽能推高共享权重的算术强度，却在 KV 缓存注意力强度 $I_{\text{KV}} = 1 / g$ 中被彻底约去。采用分组查询注意力缩减 $g$ 是缓解长文本解码带宽瓶颈的关键结构手段。
:::

## MFU 与 HFU 口径辨析及预训练预算链路

![](fig/mfu_cost_closure.svg){width=64%}

模型算力利用率 MFU 仅将算法必需最小运算量 $6 N D_{\text{step}}$ 计入分子，与有效词元训练吞吐率严格成正比。硬件算力利用率 HFU 额外包含激活重计算开销，盲目开启重计算会虚增 HFU 却拉长单步墙钟耗时并实质降低 MFU。

## 千卡集群训练卡时、工期与机房电耗闭环核算

::: {.并排 left=55%}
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

| 700B $\times$ 15T 词元 | $\text{MFU}=40\%$ | $\text{MFU}=50\%$ |
| --- | --- | --- |
| 总消耗 H100 卡时 | 442.4 万 | 353.9 万 |
| 8192 卡连续工期 | 22.50 天 | 18.00 天 |
| 机房电耗 / 租金 | 5.81 GWh / 1106 万美元 | 4.65 GWh / 885 万美元 |

训练 $700$ 亿参数、$15$ 万亿词元模型共需 $6.30 \times 10^{24}\text{ FLOP}$ 有效运算。将集群 MFU 从四成提升至五成，单次预训练即可节约 $88.5$ 万卡时与超 $221$ 万美元直接成本。
:::
