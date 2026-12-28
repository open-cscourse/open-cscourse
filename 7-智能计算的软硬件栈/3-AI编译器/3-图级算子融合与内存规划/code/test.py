"""验证 7.3.3 图级算子融合与内存规划配套代码与正文一致性。运行命令 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import fusion_mem as fm

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 推理期线性层或展平卷积层吸收批归一化参数的精确数值等价核验
W = [[0.4, -0.25, 0.8, 0.15], [-0.6, 0.35, -0.1, 0.9], [0.2, 0.7, -0.5, -0.3]]
b = [0.12, -0.08, 0.25]
gamma = [1.4, 0.85, 1.15]
beta = [-0.3, 0.2, 0.05]
mean = [0.5, -0.4, 0.1]
var = [0.25, 0.64, 0.16]
X_batch = [
    [1.2, -0.5, 0.3, 0.8],
    [-0.7, 1.5, -1.1, 0.4],
    [0.0, 0.2, 0.9, -0.6],
]
fw, fb = fm.fold_linear_bn_params(W, b, gamma, beta, mean, var, eps=1e-5)
y_ref = fm.unfused_linear_bn_forward(X_batch, W, b, gamma, beta, mean, var, eps=1e-5)
y_fold = fm.folded_linear_forward(X_batch, fw, fb)
err_bn = max(
    abs(y_ref[i][c] - y_fold[i][c])
    for i in range(len(X_batch))
    for c in range(len(W))
)
report("bn_param_folding", err_bn < 1e-12, f"max_err={err_bn:.2e}")

# 2. 矩阵乘尾声融合（MatMul + BiasAdd + GELU + ResidualAdd）片外显存流量核算
# M = N = K = 4096，FP16（2 字节），单张 4096x4096 矩阵占 32 MiB
MIB = 1024 * 1024
unfused_bytes = fm.estimate_epilogue_chain_bytes(4096, 4096, 4096, elem_bytes=2, fused=False)
fused_bytes = fm.estimate_epilogue_chain_bytes(4096, 4096, 4096, elem_bytes=2, fused=True)
saved_mib = (unfused_bytes - fused_bytes) // MIB
report(
    "epilogue_hbm_traffic",
    saved_mib == 192 and fused_bytes < unfused_bytes,
    f"unfused={unfused_bytes / MIB:.3f}MiB fused={fused_bytes / MIB:.3f}MiB saved={saved_mib}MiB",
)

# 3. 低比特权重量化 W4A16 片上即时反量化与尾声融合精确核验
x_mat = [[0.5, -1.0, 1.5, 0.25], [-0.5, 0.75, -0.25, 1.25]]
q4_w = [[2, 14, 7], [11, 3, 9], [5, 12, 0], [15, 6, 8]]
scales = [[0.1, 0.05, 0.2], [0.15, 0.08, 0.1]]
zeros = [[8, 7, 8], [7, 8, 6]]
bias_q = [0.1, -0.2, 0.05]
res_q = [[0.3, 0.1, -0.1], [0.2, 0.4, 0.0]]
y_w4 = fm.fused_w4a16_matmul_epilogue(x_mat, q4_w, scales, zeros, bias_q, res_q, group_size=2)
# 构造分步全精度反量化矩阵做对照
w_deq = [
    [scales[k // 2][n] * (q4_w[k][n] - zeros[k // 2][n]) for n in range(3)]
    for k in range(4)
]
y_w4_ref = []
for m in range(2):
    row = []
    for n in range(3):
        val = sum(x_mat[m][k] * w_deq[k][n] for k in range(4)) + bias_q[n]
        row.append((val if val > 0.0 else 0.0) + res_q[m][n])
    y_w4_ref.append(row)
err_w4 = max(abs(y_w4[m][n] - y_w4_ref[m][n]) for m in range(2) for n in range(3))
report("w4a16_on_the_fly_fusion", err_w4 < 1e-12, f"max_err={err_w4:.2e}")

# 4. 后支配树合法菱形融合放行与非法跨 opaque 成环融合拦截
# 图 A 为合法尾声菱形，0(MatMul) 流入 1(Bias)，分叉为 2(Mul) 与 3(GELU) 后汇合于 4(Add)
kinds_legal = ["opaque", "injective", "injective", "injective", "injective"]
inputs_legal = [[], [0], [1], [1], [2, 3]]
groups_legal = fm.fuse_dag_operators(kinds_legal, inputs_legal)
# 图 B 为非法成环分支，0(ReLU) 同时喂给 1(Conv2d) 和 2(Add)，2 消费 (0, 1)
# 若将 0 与 2 融合而把 1 留在外面，将产生 {0,2} -> 1 -> {0,2} 的死锁有向环
kinds_cycle = ["injective", "opaque", "injective"]
inputs_cycle = [[], [0], [0, 1]]
groups_cycle = fm.fuse_dag_operators(kinds_cycle, inputs_cycle)
report(
    "post_dominator_dag_fusion",
    groups_legal == [[0, 1, 2, 3, 4]] and groups_cycle == [[0], [1, 2]],
    f"legal={groups_legal} cycle_safe={groups_cycle}",
)

# 5. 原地覆盖替换（In-place Overwrite）多消费者冲突拦截与末尾消费者放行
# T0 被步 1 和步 4 同时消费；步 1 处 T0 尚未死亡，不可原地覆盖；T1 仅被步 2 消费且同为 12 MiB，可原地覆盖
sizes_mib = [8, 12, 12, 16, 8, 8]
dag_inputs = [[], [0], [1], [2], [0, 3], [4]]
ivs = fm.compute_liveness_intervals(sizes_mib, dag_inputs, output_ids=[5])
unsafe_ip = fm.can_inplace_overwrite(src_id=0, consumer_step=1, intervals=ivs, op_is_elementwise=True)
safe_ip = fm.can_inplace_overwrite(src_id=1, consumer_step=2, intervals=ivs, op_is_elementwise=True)
report(
    "inplace_safety_check",
    (not unsafe_ip) and safe_ip,
    f"multi_use_t0_at_1={unsafe_ip} last_use_t1_at_2={safe_ip}",
)

# 6. 活跃生命周期区间推导与按体积降序贪心静态显存偏移规划对比无复用及时间序碎片
naive_sum = sum(sizes_mib)
_, chrono_peak = fm.plan_static_memory_chronological(ivs)
offs_size, greedy_peak = fm.plan_static_memory_by_size(ivs)
# 验证任意两个时间区间有交集的张量在物理字节区间上严格无重叠
no_overlap = True
for i in range(len(ivs)):
    ni, bi, di, si = ivs[i]
    oi = offs_size[ni]
    for j in range(i + 1, len(ivs)):
        nj, bj, dj, sj = ivs[j]
        oj = offs_size[nj]
        time_inter = not (dj < bi or di < bj)
        addr_inter = not (oj + sj <= oi or oi + si <= oj)
        if time_inter and addr_inter:
            no_overlap = False
report(
    "static_memory_planning",
    no_overlap and naive_sum == 64 and chrono_peak == 48 and greedy_peak == 36,
    f"naive={naive_sum}MiB chrono={chrono_peak}MiB greedy_size={greedy_peak}MiB offsets={offs_size}",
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
