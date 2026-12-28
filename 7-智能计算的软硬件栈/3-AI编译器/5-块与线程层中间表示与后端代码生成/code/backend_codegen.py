"""7.3.5 块与线程层中间表示与后端代码生成教学示意模型（纯 Python 标准库实现）。"""
import math


def greatest_pow2_divisor(n, cap=128):
    """求非负整数 n 在不超过 cap 时的最大二次幂因子（n 为 0 时返回 cap）。"""
    if n == 0:
        return cap
    p = 1
    while p < cap and (n % (p * 2) == 0):
        p *= 2
    return p


def match_and_tensorize(loop_desc, spec):
    """校验最内层三重循环子树是否满足硬件矩阵原语规约并生成张量化改写计划。"""
    if loop_desc["inner_tile"] != spec["tile"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "tile_mismatch"}
    if loop_desc["reduce_op"] != "fma" or not loop_desc["affine_axes"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "pattern_mismatch"}
    if loop_desc["scope"] != spec["scope"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "scope_mismatch"}
    if (loop_desc["stride_a"] % spec["align"] != 0) or (loop_desc["stride_b"] % spec["align"] != 0):
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "unaligned_stride"}
    tm, tn, tk = spec["tile"]
    M, N, K = loop_desc["problem_size"]
    calls = (M // tm) * (N // tn) * (K // tk)
    return {"matched": True, "intrinsic": spec["name"], "num_calls": calls, "reason": "ok"}


def execute_tensorized_gemm(a_mat, b_mat, M, N, K, tm=16, tn=16, tk=16):
    """模拟张量化改写后的外层分块循环按微块尺寸调用硬件矩阵乘累加原语。"""
    c_mat = [[0.0 for _ in range(N)] for _ in range(M)]
    intrinsic_calls = 0
    for m0 in range(0, M, tm):
        for n0 in range(0, N, tn):
            # 片上累加寄存器片段初始化为零
            frag_c = [[0.0 for _ in range(tn)] for _ in range(tm)]
            for k0 in range(0, K, tk):
                intrinsic_calls += 1
                for mi in range(tm):
                    for ni in range(tn):
                        frag_c[mi][ni] += sum(
                            a_mat[m0 + mi][k0 + ki] * b_mat[k0 + ki][n0 + ni]
                            for ki in range(tk)
                        )
            for mi in range(tm):
                for ni in range(tn):
                    c_mat[m0 + mi][n0 + ni] = frag_c[mi][ni]
    return c_mat, intrinsic_calls


def infer_vector_width(base_offset, row_stride, inner_stride, block_cols, max_vec=8):
    """基于指针基址对齐度、行步长对齐度与内轴连续性静态推导最大合法向量化宽度。"""
    if inner_stride != 1:
        return 1
    base_align = greatest_pow2_divisor(base_offset, max_vec)
    stride_align = greatest_pow2_divisor(row_stride, max_vec)
    tile_align = greatest_pow2_divisor(block_cols, max_vec)
    return min(max_vec, base_align, stride_align, tile_align)


def estimate_warp_occupancy(base_regs, regs_per_stage, num_stages,
                            sm_total_regs=65536, warp_size=32, max_warps=64, max_thread_regs=255):
    """估算多级加载前置预取下的单线程存活寄存器数、溢出量与流式多处理器占用率。"""
    live_regs = base_regs + regs_per_stage * num_stages
    spilled_regs = max(0, live_regs - max_thread_regs)
    alloc_regs = min(live_regs, max_thread_regs)
    warps_by_reg = sm_total_regs // (alloc_regs * warp_size)
    active_warps = max(1, min(max_warps, warps_by_reg))
    return {
        "live_regs": live_regs,
        "spilled_regs": spilled_regs,
        "active_warps": active_warps,
        "occupancy": round(active_warps / max_warps, 4),
    }


CORE_PRIMITIVES = {"input", "const", "neg", "exp", "add", "mul", "div", "mean_sq", "rsqrt"}


def decompose_graph(high_level_nodes):
    """将包含复合激活与归一化的高层算子序列收编改写为核心基础原语图。"""
    prim_nodes = []
    for node in high_level_nodes:
        op, name, args = node["op"], node["name"], node["args"]
        if op in CORE_PRIMITIVES:
            prim_nodes.append(dict(node))
        elif op == "silu":
            x = args[0]
            prim_nodes.extend([
                {"op": "neg", "name": f"{name}_neg", "args": [x]},
                {"op": "exp", "name": f"{name}_exp", "args": [f"{name}_neg"]},
                {"op": "const", "name": f"{name}_one", "args": [], "val": 1.0},
                {"op": "add", "name": f"{name}_den", "args": [f"{name}_one", f"{name}_exp"]},
                {"op": "div", "name": name, "args": [x, f"{name}_den"]},
            ])
        elif op == "rms_norm":
            x, eps = args[0], node.get("eps", 1e-5)
            prim_nodes.extend([
                {"op": "mean_sq", "name": f"{name}_msq", "args": [x]},
                {"op": "const", "name": f"{name}_eps", "args": [], "val": eps},
                {"op": "add", "name": f"{name}_var", "args": [f"{name}_msq", f"{name}_eps"]},
                {"op": "rsqrt", "name": f"{name}_inv", "args": [f"{name}_var"]},
                {"op": "mul", "name": name, "args": [x, f"{name}_inv"]},
            ])
        else:
            raise ValueError(f"Unsupported composite op {op}")
    return prim_nodes


def eval_prim_graph(prim_nodes, env_inputs):
    """在一维向量输入环境上解释执行核心原语图以核验算子收编的数值等价性。"""
    env = {k: list(v) for k, v in env_inputs.items()}
    last_val = None
    for node in prim_nodes:
        op, name, args = node["op"], node["name"], node["args"]
        if op == "input":
            val = env[name]
        elif op == "const":
            ref_len = len(next(iter(env.values())))
            val = [float(node["val"])] * ref_len
        elif op == "neg":
            val = [-u for u in env[args[0]]]
        elif op == "exp":
            val = [math.exp(u) for u in env[args[0]]]
        elif op == "add":
            val = [u + v for u, v in zip(env[args[0]], env[args[1]])]
        elif op == "mul":
            val = [u * v for u, v in zip(env[args[0]], env[args[1]])]
        elif op == "div":
            val = [u / v for u, v in zip(env[args[0]], env[args[1]])]
        elif op == "mean_sq":
            xs = env[args[0]]
            ms = sum(u * u for u in xs) / len(xs)
            val = [ms] * len(xs)
        elif op == "rsqrt":
            val = [1.0 / math.sqrt(u) for u in env[args[0]]]
        else:
            raise ValueError(f"Non-primitive op {op}")
        env[name] = val
        last_val = val
    return last_val


def select_execution_backend(M, N, K, elem_bytes=2, peak_tflops=312.0, bw_gbps=2000.0,
                             lib_eff=0.85, codegen_eff=0.68, launch_us=5.0):
    """对比厂商库加独立尾声核函数与编译器全融合代码生成两套方案的端到端延迟。"""
    flops = 2.0 * M * N * K
    base_bytes = (M * K + K * N + M * N) * elem_bytes
    t_lib_gemm = max(flops / (peak_tflops * lib_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    t_epilogue = (2.0 * M * N * elem_bytes) / (bw_gbps * 1e3)
    total_lib_us = t_lib_gemm + t_epilogue + 2.0 * launch_us
    t_cg_fused = max(flops / (peak_tflops * codegen_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    total_cg_us = t_cg_fused + 1.0 * launch_us
    choice = "library_plus_epilogue" if total_lib_us <= total_cg_us else "fused_codegen"
    return {"choice": choice, "library_us": round(total_lib_us, 2), "fused_codegen_us": round(total_cg_us, 2)}
