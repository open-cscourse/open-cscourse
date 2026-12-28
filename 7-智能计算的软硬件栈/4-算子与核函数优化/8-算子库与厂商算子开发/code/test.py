"""验证 7.4.8 算子库与厂商算子开发配套代码与正文一致性（运行方式为 python3 test.py）。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import oplib_ascendc_sim as sim

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 算子库多引擎启发式过滤、外部临时工作区预算约束与形状测速缓存命中
engines = [
    {
        "name": "gemm_standard_128x128",
        "align_k": 8,
        "align_n": 8,
        "split_k": 1,
        "cost_fn": lambda M, N, K, eb: 0.42,
    },
    {
        "name": "gemm_splitk4_64x64",
        "align_k": 16,
        "align_n": 8,
        "split_k": 4,
        "cost_fn": lambda M, N, K, eb: 0.19,
    },
]
cache = {}
shape = (64, 64, 2048, 2)  # Split-K=4 需要 4 * 64 * 64 * 4 = 65536 字节临时工作区
res_zero_ws = sim.select_and_cache_engine(shape, engines, workspace_limit_bytes=0, tuning_cache=cache)
res_ample_ws = sim.select_and_cache_engine(shape, engines, workspace_limit_bytes=131072, tuning_cache=cache)
res_ample_hit = sim.select_and_cache_engine(shape, engines, workspace_limit_bytes=131072, tuning_cache=cache)
report(
    "oplib_workspace_and_cache",
    res_zero_ws["engine"] == "gemm_standard_128x128"
    and res_ample_ws["engine"] == "gemm_splitk4_64x64"
    and res_ample_ws["workspace_bytes"] == 65536
    and (not res_ample_ws["cache_hit"])
    and res_ample_hit["cache_hit"],
    f"ws0={res_zero_ws['engine']} ws128k={res_ample_ws['engine']} hit={res_ample_hit['cache_hit']}",
)

# 2. 自定义算子混合精度双容差验证（大数值相对误差合法、零附近绝对误差合法、异常值与 NaN 拦截）
ref_vals = [0.0, 1e-6, 100.0, -250.0]
fp16_good = [4e-4, 5e-4, 100.08, -250.20]  # |100.08-100| = 0.08 <= 1e-3 + 1e-3*100 = 0.101
fp16_bad = [4e-4, 5e-4, 100.35, -250.20]   # 0.35 超出双容差上限 0.101
fp16_nan = [0.0, float("nan"), 100.0, -250.0]
v_good = sim.verify_mixed_precision(fp16_good, ref_vals, dtype="fp16")
v_bad = sim.verify_mixed_precision(fp16_bad, ref_vals, dtype="fp16")
v_nan = sim.verify_mixed_precision(fp16_nan, ref_vals, dtype="fp16")
report(
    "mixed_precision_dual_tolerance",
    v_good["passed"] and (not v_bad["passed"]) and v_nan["reason"] == "non_finite",
    f"good={v_good['passed']} bad={v_bad['reason']} nan={v_nan['reason']}",
)

# 3. 达芬奇 32 字节（16 个 FP16 元素）对齐约束下的多核与核内尾块切分
total_n = 1005
schedules = sim.compute_spmd_tiling(total_n, num_cores=4, ub_tile_cap=128, elem_bytes=2, align_bytes=32)
covered = sum(s["core_len"] for s in schedules)
non_tail_aligned = all(s["core_len"] % 16 == 0 for s in schedules[:-1] if s["core_len"] > 0)
offsets_contiguous = all(
    schedules[i]["global_offset"] + schedules[i]["core_len"] == schedules[i + 1]["global_offset"]
    for i in range(len(schedules) - 1)
)
report(
    "spmd_aligned_tiling",
    covered == total_n and non_tail_aligned and offsets_contiguous,
    f"covered={covered}/{total_n} per_core={[s['core_len'] for s in schedules]}",
)

# 4. TQue 容量受限缓冲池泄漏检测（连续申请超过 buffer_num 次未释放必须立即报错）
q_test = sim.TQue("VECIN_TEST", buffer_num=2, tile_cap=16)
b0 = q_test.alloc_tensor()
b1 = q_test.alloc_tensor()
leak_caught = False
try:
    q_test.alloc_tensor()
except RuntimeError:
    leak_caught = True
q_test.free_tensor(b0)
q_test.free_tensor(b1)
report("tque_buffer_lifecycle", leak_caught and len(q_test.free_pool) == 2, f"leak_caught={leak_caught}")

# 5. SPMD 多核并发执行三级流水 AXPY 核函数（含非整除尾块数值精确性校验）
alpha = 2.5
x_gm = [float((i * 7 + 3) % 29) * 0.25 for i in range(total_n)]
y_gm = [float((i * 5 + 1) % 19) * -0.5 for i in range(total_n)]
z_gm = [0.0] * total_n
for s in schedules:
    sim.run_aicore_axpy_pipeline(x_gm, y_gm, z_gm, alpha, s, buffer_num=2)
max_axpy_err = max(abs(z_gm[i] - (alpha * x_gm[i] + y_gm[i])) for i in range(total_n))
report("spmd_aicore_three_stage_axpy", max_axpy_err == 0.0, f"max_err={max_axpy_err}")

# 6. 单缓冲（BUFFER_NUM=1）与乒乓双缓冲（BUFFER_NUM=2）的三级流水周期重叠对比
# 设 6 个分块，搬入、计算、搬出各耗时 10 拍；单缓冲下输入槽必须在 Compute 结束后才释放，
# 第 i+1 块 CopyIn 只能等第 i 块 Compute 完成（第 0 块 0..30，后续每块推进 20 拍，共 30 + 5*20 = 130 拍）；
# 双缓冲下两块缓冲交替使用，稳态每 10 拍产出一块，总耗时降至 10*6 + 20 = 80 拍。
sim_b1 = sim.simulate_pipeline_cycles(num_tiles=6, t_in=10, t_comp=10, t_out=10, buffer_num=1)
sim_b2 = sim.simulate_pipeline_cycles(num_tiles=6, t_in=10, t_comp=10, t_out=10, buffer_num=2)
report(
    "pingpong_double_buffer_overlap",
    sim_b1["total_cycles"] == 130 and sim_b2["total_cycles"] == 80,
    f"single_buf={sim_b1['total_cycles']}cyc double_buf={sim_b2['total_cycles']}cyc",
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
