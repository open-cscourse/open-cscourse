"""验证 7.4.5 Triton 与核函数编程语言配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import block_lang as bl

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 非整除长度（N = 1000，BLOCK = 256，共 4 个程序块）带掩码向量加法
N = 1000
BLOCK = 256
x = [float(i) * 0.5 for i in range(N)]
y = [float(N - i) * 0.25 for i in range(N)]
out = [-999.0] * N
num_progs = math.ceil(N / BLOCK)
bl.launch_1d_grid(num_progs, bl.vector_add_block_kernel, x, y, out, N, BLOCK)
err_vadd = max(abs(out[i] - (x[i] + y[i])) for i in range(N))
report("masked_vector_add", num_progs == 4 and err_vadd == 0.0, f"progs={num_progs} max_err={err_vadd}")

# 2. 行级融合 Softmax（含大数值平移防溢出与非 2 的幂列宽掩码，3 行 x 100 列，BLOCK = 128）
R, C, BS = 3, 100, 128
logits = [1000.0 + ((r * 17 + c * 7) % 13) * 0.3 for r in range(R) for c in range(C)]
probs = [-1.0] * (R * C)
for r in range(R):
    bl.fused_row_softmax_kernel(logits, probs, C, BS, r)
row_sums_ok = all(abs(sum(probs[r * C : (r + 1) * C]) - 1.0) < 1e-12 for r in range(R))
# 核对第 0 行与精确参考值
row0 = logits[:C]
m0 = max(row0)
ex0 = [math.exp(v - m0) for v in row0]
ref0 = [e / sum(ex0) for e in ex0]
err_sm = max(abs(probs[c] - ref0[c]) for c in range(C))
report("fused_row_softmax", row_sums_ok and err_sm < 1e-12, f"max_err={err_sm:.2e}")

# 3. 二维分块矩阵乘法（非整除边界 M=35, N=29, K=42，分块 BM=16, BN=16, BK=16）
M, N_mat, K = 35, 29, 42
BM, BN, BK = 16, 16, 16
A = [((i * 5 + k * 3) % 11 - 5) * 0.25 for i in range(M) for k in range(K)]
B = [((k * 7 + j * 2) % 9 - 4) * 0.5 for k in range(K) for j in range(N_mat)]
C_out = [0.0] * (M * N_mat)
for pm in range(math.ceil(M / BM)):
    for pn in range(math.ceil(N_mat / BN)):
        bl.matmul_block_kernel(A, B, C_out, M, N_mat, K, pm, pn, BM, BN, BK)
C_ref = [
    sum(A[i * K + k] * B[k * N_mat + j] for k in range(K))
    for i in range(M)
    for j in range(N_mat)
]
err_mm = max(abs(u - v) for u, v in zip(C_out, C_ref))
report("blocked_matmul_2d", err_mm < 1e-12, f"max_err={err_mm:.2e}")

# 4. 共享内存列读取的 32 路存储体冲突与异或 Swizzle 零冲突对比
c_plain = bl.shared_bank_conflicts(32, row_stride=32, use_swizzle=False, num_banks=32)
c_swiz = bl.shared_bank_conflicts(32, row_stride=32, use_swizzle=True, num_banks=32)
report("swizzle_bank_conflict", c_plain == 32 and c_swiz == 1, f"plain={c_plain}-way swizzled={c_swiz}-way")

# 5. 自动调优配置过滤（96 KiB SRAM 上限下淘汰超限大块，选出最优合法分块）
cands = [
    {"BM": 64, "BN": 64, "BK": 32, "num_warps": 4, "num_stages": 2},    # 16 KiB
    {"BM": 128, "BN": 128, "BK": 32, "num_warps": 8, "num_stages": 3},  # 48 KiB
    {"BM": 256, "BN": 256, "BK": 64, "num_warps": 8, "num_stages": 4},  # 256 KiB -> 超出 96 KiB 上限被过滤
]
ranked = bl.filter_and_score_configs(1024, 1024, 1024, cands, sram_limit_bytes=98304, elem_bytes=2)
best_cfg = ranked[0][2]
report(
    "autotune_filter",
    len(ranked) == 2 and best_cfg["BM"] == 128 and ranked[0][1] == 49152,
    f"valid={len(ranked)} best_BM={best_cfg['BM']} sram={ranked[0][1]}",
)

# 6. 智能体核函数验证闭环（拦截违规调库、拦截边界漏掩码错误、放行正确加速实现）
tests = [[1.0, -2.0, 3.5], [0.0, 4.0, -1.5, 2.0, 0.5]]
ref_relu = lambda xs: [v if v > 0.0 else 0.0 for v in xs]
buggy_relu = lambda xs: [v if v > 0.0 else 0.0 for v in xs[:-1]] + [-1.0]
r_cheat = bl.evaluate_generated_kernel(ref_relu, ref_relu, tests, 1.2, 0.4, uses_forbidden_call=True, speedup_p=1.5)
r_bug = bl.evaluate_generated_kernel(buggy_relu, ref_relu, tests, 1.2, 0.4, uses_forbidden_call=False, speedup_p=1.5)
r_good = bl.evaluate_generated_kernel(ref_relu, ref_relu, tests, 1.2, 0.5, uses_forbidden_call=False, speedup_p=1.5)
report(
    "agent_kernel_eval",
    (not r_cheat["correct"]) and (not r_bug["correct"]) and r_good["correct"] and r_good["fast_p"],
    f"cheat={r_cheat['reason']} bug={r_bug['reason']} good_speedup={r_good['speedup']}x",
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
