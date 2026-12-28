"""验证 5.2.3 Roofline 模型与负载核算配套代码与正文一致性，运行方式为 python3 test.py。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import roofline_accounting as ra

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 经典屋顶线模型与 CPU / H100 双平台算子瓶颈分类校验
cpu_vecadd = ra.roofline_bound(1.0, 24.0, peak_gflops=1536.0, peak_bw_gbps=100.0)
cpu_gemm = ra.roofline_bound(
    2.0 * (2048 ** 3), 3.0 * (2048 ** 2) * 8.0, peak_gflops=1536.0, peak_bw_gbps=100.0
)
h100_gemv = ra.roofline_bound(
    2.0 * (4096 ** 2), 2.0 * (4096 ** 2), peak_gflops=989000.0, peak_bw_gbps=3350.0
)
h100_gemm = ra.roofline_bound(
    2.0 * (4096 ** 3), 3.0 * (4096 ** 2) * 2.0, peak_gflops=989000.0, peak_bw_gbps=3350.0
)
classic_ok = (
    abs(cpu_vecadd["ridge_point"] - 15.36) < 1e-9
    and abs(cpu_vecadd["attainable_gflops"] - 100.0 / 24.0) < 1e-9
    and cpu_vecadd["regime"] == "memory_bound"
    and cpu_gemm["regime"] == "compute_bound"
    and abs(cpu_gemm["attainable_gflops"] - 1536.0) < 1e-9
    and abs(h100_gemv["ridge_point"] - 989000.0 / 3350.0) < 1e-9
    and abs(h100_gemv["attainable_gflops"] - 3350.0) < 1e-9
    and h100_gemv["regime"] == "memory_bound"
    and h100_gemm["regime"] == "compute_bound"
    and abs(h100_gemm["attainable_gflops"] - 989000.0) < 1e-9
)
report(
    "classic_roofline_dual_platform",
    classic_ok,
    f"CPU_I*={cpu_vecadd['ridge_point']:.2f} VecAdd={cpu_vecadd['attainable_gflops']:.2f}G "
    f"H100_I*={h100_gemv['ridge_point']:.1f} GEMV={h100_gemv['attainable_gflops']:.0f}G",
)

# 2. 多级存储与多层算力天花板 Roofline 瓶颈归因及跨步长缓存行放大检验
work = 2.0 * (2048 ** 3)
h100_bw = {"SRAM": 33000.0, "L2": 12000.0, "HBM": 3350.0, "PCIe": 64.0}
pcie_bound = ra.hierarchical_roofline(
    work,
    level_bytes={"HBM": work / 400.0, "PCIe": work / 100.0},
    level_bw_gbps=h100_bw,
    compute_ceilings_gflops={"tensor_core": 989000.0},
)
no_tc_bound = ra.hierarchical_roofline(
    work,
    level_bytes={"SRAM": work / 64.0, "L2": work / 160.0, "HBM": work / 512.0},
    level_bw_gbps=h100_bw,
    compute_ceilings_gflops={"fp32_vector": 67000.0, "tensor_core": 989000.0},
)
stride8_cpu = ra.roofline_bound(2.0, 64.0, peak_gflops=1536.0, peak_bw_gbps=100.0)
hier_ok = (
    pcie_bound["bottleneck"] == "bw_PCIe"
    and abs(pcie_bound["attainable_gflops"] - 6400.0) < 1e-6
    and no_tc_bound["bottleneck"] == "compute_fp32_vector"
    and abs(no_tc_bound["attainable_gflops"] - 67000.0) < 1e-6
    and abs(stride8_cpu["intensity"] - 1.0 / 32.0) < 1e-12
)
report(
    "hierarchical_and_multi_ceiling_roofline",
    hier_ok,
    f"pcie={pcie_bound['bottleneck']}({pcie_bound['attainable_gflops']:.0f}G) "
    f"notc={no_tc_bound['bottleneck']} stride8_I={stride8_cpu['intensity']:.5f}",
)

# 3. 带宽平衡系统法则与分块矩阵乘最小块宽及片上 SRAM 容量下界推导
cpu_tile = ra.min_gemm_tile_size(1536.0, 100.0, elem_bytes=8, num_tiles=3)
h100_hbm_tile = ra.min_gemm_tile_size(989000.0, 3350.0, elem_bytes=2, num_tiles=3)
h100_l2_tile = ra.min_gemm_tile_size(989000.0, 12000.0, elem_bytes=2, num_tiles=3)
tile_ok = (
    cpu_tile["b_min"] == 123.0
    and 32 * 1024 < cpu_tile["sram_bytes"] < 512 * 1024
    and h100_hbm_tile["b_min"] == 591.0
    and h100_hbm_tile["sram_bytes"] > 2.0e6
    and h100_l2_tile["b_min"] == 165.0
    and h100_l2_tile["sram_bytes"] < 228 * 1024
)
report(
    "balanced_tiling_sram_lower_bound",
    tile_ok,
    f"CPU_bmin={cpu_tile['b_min']:.0f}({cpu_tile['sram_bytes']/1024:.1f}KiB) "
    f"H100_HBM_bmin={h100_hbm_tile['b_min']:.0f}({h100_hbm_tile['sram_bytes']/1e6:.2f}MB) "
    f"H100_L2_bmin={h100_l2_tile['b_min']:.0f}({h100_l2_tile['sram_bytes']/1024:.1f}KiB)",
)

# 4. 稠密 Transformer 参数量、6ND 训练法则、二次注意力项交叉点与 16B/参数显存核算
m_short = ra.transformer_accounting(
    n_layers=32, d_model=4096, d_ff=11008, vocab_size=32000, batch_size=4, seq_len=2048
)
m_long = ra.transformer_accounting(
    n_layers=32, d_model=4096, d_ff=11008, vocab_size=32000, batch_size=1, seq_len=65536
)
expected_non_emb = 32 * (4 * 4096 * 4096 + 3 * 4096 * 11008)
expected_total = expected_non_emb + 32000 * 4096
short_attn_share = m_short["fwd_attn_flops"] / m_short["fwd_linear_flops"]
long_attn_share = m_long["fwd_attn_flops"] / m_long["fwd_linear_flops"]
tf_ok = (
    abs(m_short["total_params"] - expected_total) < 1e-3
    and abs(m_short["state_mem_bytes"] - 16.0 * expected_total) < 1e-3
    and abs(m_short["train_recompute_flops"] / m_short["train_model_flops"] - 4.0 / 3.0) < 1e-12
    and short_attn_share < 0.10
    and long_attn_share > 2.0
    and m_short["prefill_intensity"] > 295.2
)
report(
    "transformer_6nd_memory_and_long_context",
    tf_ok,
    f"N={m_short['total_params']/1e9:.2f}B mem={m_short['state_mem_bytes']/1e9:.1f}GB "
    f"attn_ratio_2k={short_attn_share:.3f} attn_ratio_64k={long_attn_share:.2f}",
)

# 5. 自回归推理预填充与逐词元解码对比及键值缓存带宽墙（注意力强度不随批大小增长）
dec_b1 = ra.decode_step_intensity(
    n_layers=32, d_model=4096, d_ff=11008, vocab_size=32000, batch_size=1, context_len=4096
)
dec_b64 = ra.decode_step_intensity(
    n_layers=32, d_model=4096, d_ff=11008, vocab_size=32000, batch_size=64, context_len=4096
)
dec_gqa8 = ra.decode_step_intensity(
    n_layers=32, d_model=4096, d_ff=11008, vocab_size=32000, batch_size=64,
    context_len=4096, kv_group_ratio=0.125
)
decode_ok = (
    abs(dec_b1["linear_intensity"] - 1.0) < 1e-12
    and abs(dec_b64["linear_intensity"] - 64.0) < 1e-12
    and abs(dec_b1["kv_attn_intensity"] - 1.0) < 1e-12
    and abs(dec_b64["kv_attn_intensity"] - 1.0) < 1e-12
    and abs(dec_gqa8["kv_attn_intensity"] - 8.0) < 1e-12
    and dec_b64["total_intensity"] < dec_b64["linear_intensity"]
)
report(
    "inference_decode_and_kv_cache_intensity",
    decode_ok,
    f"B1_I={dec_b1['total_intensity']:.2f} B64_lin={dec_b64['linear_intensity']:.0f} "
    f"B64_kv_I={dec_b64['kv_attn_intensity']:.1f} B64_tot_I={dec_b64['total_intensity']:.1f}",
)

# 6. MFU 与 HFU 口径辨析及 70B x 15T 词元千卡集群训练卡时、周期与成本闭环
n_70b = 7.0e10
d_15t = 1.5e13
step_toks = 16_777_216  # 16M 全局批词元
num_gpus = 8192
target_per_gpu_tflops = 989.0 * 0.40
step_time_40 = (6.0 * n_70b * step_toks) / (num_gpus * target_per_gpu_tflops * 1e12)
cost_40 = ra.training_cost_accounting(n_70b, d_15t, step_toks, step_time_40, num_gpus)
step_time_50 = step_time_40 * (0.40 / 0.50)
cost_50 = ra.training_cost_accounting(n_70b, d_15t, step_toks, step_time_50, num_gpus)
saved_gpu_h = cost_40["gpu_hours"] - cost_50["gpu_hours"]
cost_ok = (
    abs(cost_40["mfu"] - 0.40) < 1e-9
    and abs(cost_40["hfu"] - 0.40 * 4.0 / 3.0) < 1e-9
    and abs(cost_40["total_flops"] - 6.3e24) < 1e-9
    and 4.40e6 < cost_40["gpu_hours"] < 4.45e6
    and 22.4 < cost_40["wall_days"] < 22.6
    and saved_gpu_h > 8.8e5
)
report(
    "mfu_hfu_and_cluster_training_cost",
    cost_ok,
    f"MFU={cost_40['mfu']:.2f} HFU={cost_40['hfu']:.3f} "
    f"GPUh={cost_40['gpu_hours']/1e6:.2f}M days={cost_40['wall_days']:.2f} "
    f"saved_40to50={saved_gpu_h/1e5:.2f}e5h",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
