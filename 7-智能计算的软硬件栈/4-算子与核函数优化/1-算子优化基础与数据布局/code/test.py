"""验证 7.4.1 算子优化基础与数据布局配套代码与正文一致性 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import layout_opt as lo

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 屋顶线模型瓶颈分类与拐点验证（峰值算力 312 TFLOP/s，峰值带宽 2.0 TB/s，拐点 156 FLOP/Byte）
PEAK_FLOPS = 312e12
PEAK_BW = 2.0e12
# 半精度向量加法，每元素读 2 个写 1 个共 6 字节，完成 1 次浮点加法
r_vadd = lo.roofline_classify(flops=1e8, bytes_moved=6e8, peak_flops_per_sec=PEAK_FLOPS, peak_bw_bytes_per_sec=PEAK_BW)
# 半精度 4096 x 4096 x 4096 矩阵乘法，W = 2*4096^3，最少片外读写 Q = 3 * 4096^2 * 2 字节
n_mm = 4096
r_gemm = lo.roofline_classify(
    flops=2 * (n_mm ** 3),
    bytes_moved=3 * (n_mm ** 2) * 2,
    peak_flops_per_sec=PEAK_FLOPS,
    peak_bw_bytes_per_sec=PEAK_BW,
)
# 批量为 1 的矩阵向量乘（M=1, N=4096, K=4096），权重只用一次，退化为访存受限
r_gemv = lo.roofline_classify(
    flops=2 * 1 * n_mm * n_mm,
    bytes_moved=(1 * n_mm + n_mm * n_mm + 1 * n_mm) * 2,
    peak_flops_per_sec=PEAK_FLOPS,
    peak_bw_bytes_per_sec=PEAK_BW,
)
report(
    "roofline_bottleneck",
    abs(r_vadd["ridge_point"] - 156.0) < 1e-9
    and r_vadd["bottleneck"] == "memory-bound"
    and r_gemm["bottleneck"] == "compute-bound"
    and r_gemv["bottleneck"] == "memory-bound"
    and abs(r_gemm["arithmetic_intensity"] - 4096.0 / 3.0) < 1e-6,
    f"ridge={r_vadd['ridge_point']:.1f} vadd_ai={r_vadd['arithmetic_intensity']:.3f} gemm_ai={r_gemm['arithmetic_intensity']:.1f} gemv_ai={r_gemv['arithmetic_intensity']:.2f}",
)

# 2. 二维可分离滤波的运算量、片外流量核算及非整除边界数值等价性检验
m_sep = lo.separable_filter_metrics(H=1024, W=1024, K=5, tile_h=32, tile_w=32, elem_bytes=4)
flops_cut = m_sep["tiled_fused"]["flops"] < 0.45 * m_sep["direct_2d"]["flops"]
dram_cut = m_sep["tiled_fused"]["dram_bytes"] < 0.60 * m_sep["unfused_two_pass"]["dram_bytes"]
sram_fit = m_sep["tiled_fused"]["tile_sram_bytes"] < 49152  # 远小于 48 KiB 片上共享内存

H_t, W_t, K_t = 37, 43, 5
v_ker = [0.0625, 0.25, 0.375, 0.25, 0.0625]
h_ker = [-1.0, -2.0, 0.0, 2.0, 1.0]
img = [
    [((r * 13 + c * 7) % 19 - 9) * 0.25 for c in range(W_t + K_t - 1)]
    for r in range(H_t + K_t - 1)
]
out_tiled = lo.tiled_separable_conv2d(img, v_ker, h_ker, tile_h=16, tile_w=16)
out_direct = [
    [
        sum(
            img[r + kr][c + kc] * (v_ker[kr] * h_ker[kc])
            for kr in range(K_t)
            for kc in range(K_t)
        )
        for c in range(W_t)
    ]
    for r in range(H_t)
]
max_conv_err = max(
    abs(out_tiled[r][c] - out_direct[r][c]) for r in range(H_t) for c in range(W_t)
)
report(
    "separable_filter_tiling",
    flops_cut and dram_cut and sram_fit and max_conv_err < 1e-12,
    f"direct_flops={m_sep['direct_2d']['flops']} unfused_dram={m_sep['unfused_two_pass']['dram_bytes']} fused_dram={m_sep['tiled_fused']['dram_bytes']} sram={m_sep['tiled_fused']['tile_sram_bytes']} err={max_conv_err:.2e}",
)

# 3. 单缓冲串行对比乒乓双缓冲流水周期计算
N_tiles, t_load, t_comp = 8, 100, 120
cyc_single = lo.pipeline_cycles(N_tiles, t_load, t_comp, double_buffer=False)
cyc_double = lo.pipeline_cycles(N_tiles, t_load, t_comp, double_buffer=True)
expected_single = N_tiles * (t_load + t_comp)
expected_double = t_load + (N_tiles - 1) * max(t_load, t_comp) + t_comp
report(
    "double_buffer_pipeline",
    cyc_single == expected_single and cyc_double == expected_double and cyc_double < cyc_single,
    f"single={cyc_single} double={cyc_double} speedup={cyc_single / cyc_double:.2f}x",
)

# 4. 层次化形状与步长布局代数、合并化简与零步长多设备复制布局验证
# 4 x 8 行主序矩阵按 2 x 4 子块重组织为 ((块间行, 块间列), (块内行, 块内列))
tiled_view = lo.Layout(((2, 2), (2, 4)), ((16, 4), (8, 1)))
# 未交换块内外轴前的原始层次拆分 ((块间行, 块内行), (块间列, 块内列)) 应当可完全化简回 (32,) : (1,)
unpermuted_tiled = lo.Layout(((2, 2), (2, 4)), ((16, 8), (4, 1)))
coal_full = unpermuted_tiled.coalesce_row_major()
coal_perm = tiled_view.coalesce_row_major()

# 核对所有子块坐标与原始行主序地址 R * 8 + C 完全一致
tile_addr_ok = True
for rt in range(2):
    for ct in range(2):
        for ri in range(2):
            for ci in range(4):
                R, C = rt * 2 + ri, ct * 4 + ci
                if tiled_view(((rt, ct), (ri, ci))) != R * 8 + C:
                    tile_addr_ok = False

# 零步长表达 4 卡广播复制布局 ((M=2, K=3, Device=4), (3, 1, 0))
rep_layout = lo.Layout((2, 3, 4), (3, 1, 0))
rep_ok = len({rep_layout((1, 2, dev)) for dev in range(4)}) == 1 and rep_layout((1, 2, 3)) == 5
report(
    "hierarchical_layout_algebra",
    tile_addr_ok
    and coal_full.shape == (32,)
    and coal_full.stride == (1,)
    and coal_perm.shape == (2, 2, 2, 4)
    and rep_ok,
    f"coal_full={coal_full.shape}:{coal_full.stride} coal_perm={coal_perm.shape}:{coal_perm.stride}",
)

# 5. 四维特征图 NCHW、NHWC 与分形分块 NC1HWC0 物理双射与内层连续性验证
N_f, C_f, H_f, W_f, C0 = 1, 4, 2, 2, 2
nchw, nhwc, nc1hwc0 = lo.make_feature_layouts(N_f, C_f, H_f, W_f, c0=C0)
addrs_nchw = set()
addrs_nhwc = set()
addrs_fractal = set()
inner_vec_contiguous = True
for c in range(C_f):
    for h in range(H_f):
        for w in range(W_f):
            addrs_nchw.add(nchw((0, c, h, w)))
            addrs_nhwc.add(nhwc((0, h, w, c)))
            addrs_fractal.add(nc1hwc0((0, c // C0, h, w, c % C0)))
for c1 in range(C_f // C0):
    for h in range(H_f):
        for w in range(W_f):
            if nc1hwc0((0, c1, h, w, 1)) - nc1hwc0((0, c1, h, w, 0)) != 1:
                inner_vec_contiguous = False
total_elems = N_f * C_f * H_f * W_f
report(
    "feature_map_layouts",
    len(addrs_nchw) == total_elems
    and len(addrs_nhwc) == total_elems
    and len(addrs_fractal) == total_elems
    and inner_vec_contiguous,
    f"bijection_size={total_elems} c0_stride_1={inner_vec_contiguous}",
)

# 6. 异或 Swizzle(B, M, S) 的零空间开销对合双射性、标量与 128 位向量化零存储体冲突验证
# (a) 32 x 32 标量字块 Swizzle(5, 0, 5)
bijection_1024 = {lo.swizzle_offset(a, 5, 0, 5) for a in range(1024)} == set(range(1024))
involution_1024 = all(lo.swizzle_offset(lo.swizzle_offset(a, 5, 0, 5), 5, 0, 5) == a for a in range(1024))
col0_plain = [r * 32 + 0 for r in range(32)]
col0_swiz = [lo.swizzle_offset(r * 32 + 0, 5, 0, 5) for r in range(32)]
row3_swiz = [lo.swizzle_offset(3 * 32 + c, 5, 0, 5) for c in range(32)]
ways_plain_32 = lo.max_bank_conflict_ways(col0_plain, num_banks=32)
ways_col_32 = lo.max_bank_conflict_ways(col0_swiz, num_banks=32)
ways_row_32 = lo.max_bank_conflict_ways(row3_swiz, num_banks=32)

# (b) 8 x 32 字块 128 位四字向量化加载 Swizzle(3, 2, 3)，保持每组 4 个字连续且按列向量组无冲突
vec_col_plain = [r * 32 + k for r in range(8) for k in range(4)]
vec_col_swiz = [lo.swizzle_offset(r * 32 + k, 3, 2, 3) for r in range(8) for k in range(4)]
vec_align_ok = all(
    lo.swizzle_offset(r * 32 + k, 3, 2, 3) == lo.swizzle_offset(r * 32, 3, 2, 3) + k
    for r in range(8)
    for k in range(4)
)
ways_vec_plain = lo.max_bank_conflict_ways(vec_col_plain, num_banks=32)
ways_vec_swiz = lo.max_bank_conflict_ways(vec_col_swiz, num_banks=32)
report(
    "xor_swizzle_bank_free",
    bijection_1024
    and involution_1024
    and ways_plain_32 == 32
    and ways_col_32 == 1
    and ways_row_32 == 1
    and vec_align_ok
    and ways_vec_plain == 8
    and ways_vec_swiz == 1,
    f"scalar={ways_plain_32}->({ways_row_32},{ways_col_32}) vec4={ways_vec_plain}->{ways_vec_swiz}",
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
