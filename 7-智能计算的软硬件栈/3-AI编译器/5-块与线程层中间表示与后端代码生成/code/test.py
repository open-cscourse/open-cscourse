"""验证 7.3.5 块与线程层中间表示与后端代码生成配套代码与正文一致性。运行方式为 python3 test.py。"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import backend_codegen as bc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 张量化语法子树匹配与数值等价验证（合规模板匹配成功，非对齐步长与错误分块被拦截）
spec_mma = {"name": "mma.sync.m16n16k16.f16", "tile": (16, 16, 16), "scope": "shared", "align": 8}
good_loop = {
    "problem_size": (64, 48, 32),
    "inner_tile": (16, 16, 16),
    "reduce_op": "fma",
    "affine_axes": True,
    "scope": "shared",
    "stride_a": 32,
    "stride_b": 48,
}
bad_stride_loop = dict(good_loop, stride_b=50)
bad_scope_loop = dict(good_loop, scope="global")
r_ok = bc.match_and_tensorize(good_loop, spec_mma)
r_bad1 = bc.match_and_tensorize(bad_stride_loop, spec_mma)
r_bad2 = bc.match_and_tensorize(bad_scope_loop, spec_mma)
report(
    "tensorize_ast_matching",
    r_ok["matched"] and r_ok["num_calls"] == 24 and (not r_bad1["matched"]) and (not r_bad2["matched"]),
    f"calls={r_ok['num_calls']} bad1={r_bad1['reason']} bad2={r_bad2['reason']}",
)

# 2. 张量化微块执行与朴素标量三重循环矩阵乘的精确数值等价检验
M, N, K = 32, 48, 32
A = [[((i * 7 + k * 3) % 13 - 6) * 0.25 for k in range(K)] for i in range(M)]
B = [[((k * 5 + j * 11) % 9 - 4) * 0.5 for j in range(N)] for k in range(K)]
C_ten, n_calls = bc.execute_tensorized_gemm(A, B, M, N, K, tm=16, tn=16, tk=16)
C_ref = [[sum(A[i][k] * B[k][j] for k in range(K)) for j in range(N)] for i in range(M)]
max_err = max(abs(C_ten[i][j] - C_ref[i][j]) for i in range(M) for j in range(N))
report("tensorize_gemm_equivalence", n_calls == 12 and max_err < 1e-12, f"calls={n_calls} err={max_err:.2e}")

# 3. 连续性与对齐度格推导向量化宽度（对齐连续时推导为 8 元素宽加载，非对齐或跨步时自动回退）
w_full = bc.infer_vector_width(base_offset=64, row_stride=128, inner_stride=1, block_cols=64, max_vec=8)
w_unaligned = bc.infer_vector_width(base_offset=68, row_stride=128, inner_stride=1, block_cols=64, max_vec=8)
w_strided = bc.infer_vector_width(base_offset=64, row_stride=128, inner_stride=2, block_cols=64, max_vec=8)
report(
    "vectorization_lattice_analysis",
    w_full == 8 and w_unaligned == 4 and w_strided == 1,
    f"full={w_full} unaligned={w_unaligned} strided={w_strided}",
)

# 4. 软件加载前置预取级数对存活寄存器、占用率及寄存器溢出的影响
occ_s2 = bc.estimate_warp_occupancy(base_regs=64, regs_per_stage=32, num_stages=2)
occ_s4 = bc.estimate_warp_occupancy(base_regs=64, regs_per_stage=32, num_stages=4)
occ_s7 = bc.estimate_warp_occupancy(base_regs=64, regs_per_stage=32, num_stages=7)
report(
    "prefetch_register_occupancy",
    occ_s2["occupancy"] > occ_s4["occupancy"] and occ_s4["spilled_regs"] == 0 and occ_s7["spilled_regs"] > 0,
    f"s2_occ={occ_s2['occupancy']} s4_occ={occ_s4['occupancy']} s7_spill={occ_s7['spilled_regs']}",
)

# 5. 算子集收编（RMSNorm 接 SiLU 复合图拆解为核心原语图并验证数值等价）
hl_graph = [
    {"op": "input", "name": "x", "args": []},
    {"op": "rms_norm", "name": "norm_x", "args": ["x"], "eps": 1e-5},
    {"op": "silu", "name": "out", "args": ["norm_x"]},
]
prim_graph = bc.decompose_graph(hl_graph)
all_prim = all(node["op"] in bc.CORE_PRIMITIVES for node in prim_graph)
vec_x = [1.2, -0.8, 2.5, -1.5, 0.4, 3.0, -2.2, 0.9]
prim_out = bc.eval_prim_graph(prim_graph, {"x": vec_x})
msq = sum(v * v for v in vec_x) / len(vec_x)
inv_rms = 1.0 / math.sqrt(msq + 1e-5)
ref_out = [(v * inv_rms) / (1.0 + math.exp(-(v * inv_rms))) for v in vec_x]
err_decomp = max(abs(u - v) for u, v in zip(prim_out, ref_out))
report(
    "operator_decomposition",
    all_prim and len(prim_graph) == 11 and err_decomp < 1e-12,
    f"prim_nodes={len(prim_graph)} err={err_decomp:.2e}",
)

# 6. 厂商算子库分派对比编译器全融合代码生成的择优决策反转（大 K 选厂商库，小 K 访存主导选全融合）
dec_large_k = bc.select_execution_backend(M=4096, N=4096, K=4096)
dec_small_k = bc.select_execution_backend(M=4096, N=4096, K=64)
report(
    "hybrid_library_dispatch",
    dec_large_k["choice"] == "library_plus_epilogue" and dec_small_k["choice"] == "fused_codegen",
    f"largeK={dec_large_k['choice']}({dec_large_k['library_us']}us) "
    f"smallK={dec_small_k['choice']}({dec_small_k['fused_codegen_us']}us)",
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
