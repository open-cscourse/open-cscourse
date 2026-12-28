"""7.4.8 算子库与厂商算子开发配套教学示意模型（纯 Python 标准库实现）。

包含四个核心机制的最小可运行模型
1. 工业级算子库的多引擎启发式过滤、外部临时工作区字节核算与形状测速缓存调度器；
2. 自定义算子工程验收中的多精度动态双容差数值校验器；
3. 面向达芬奇架构 32 字节对齐约束的 SPMD 多核与核内分块切分计算器；
4. 基于容量受限队列 TQue 四步原语的三级流水执行器与乒乓双缓冲周期重叠模拟器。
"""
from collections import deque
import math


def select_and_cache_engine(shape_key, engines, workspace_limit_bytes, tuning_cache):
    """在调用方给定的临时工作区预算内过滤合法微内核引擎，实测选优并写入形状缓存。"""
    cache_key = (shape_key, workspace_limit_bytes)
    if cache_key in tuning_cache:
        winner = tuning_cache[cache_key]
        return {"engine": winner["name"], "workspace_bytes": winner["ws"], "cache_hit": True}
    M, N, K, elem_bytes = shape_key
    best = None
    for eng in engines:
        # 校验硬件对齐约束与外部临时工作区显存上限
        if K % eng["align_k"] != 0 or N % eng["align_n"] != 0:
            continue
        ws_bytes = (eng["split_k"] * M * N * 4) if eng["split_k"] > 1 else 0
        if ws_bytes > workspace_limit_bytes:
            continue
        est_ms = eng["cost_fn"](M, N, K, elem_bytes)
        if best is None or est_ms < best["ms"]:
            best = {"name": eng["name"], "ws": ws_bytes, "ms": est_ms}
    if best is None:
        raise RuntimeError("没有满足当前对齐约束与工作区显存上限的可用微内核引擎")
    tuning_cache[cache_key] = best
    return {"engine": best["name"], "workspace_bytes": best["ws"], "cache_hit": False}


DTYPE_TOLERANCES = {
    "fp32": (1e-5, 1e-5),
    "fp16": (1e-3, 1e-3),
    "bf16": (1e-2, 1.6e-2),
}


def verify_mixed_precision(cand_out, ref_fp64, dtype="fp16", max_outlier_ratio=0.0):
    """按目标数据类型的绝对容差与相对容差联合准则核验候选算子输出与高精度参考值。"""
    if len(cand_out) != len(ref_fp64):
        return {"passed": False, "reason": "length_mismatch", "max_abs_err": math.inf}
    atol, rtol = DTYPE_TOLERANCES[dtype]
    outliers = 0
    max_abs_err = 0.0
    for u, v in zip(cand_out, ref_fp64):
        if math.isnan(u) or math.isinf(u):
            return {"passed": False, "reason": "non_finite", "max_abs_err": math.inf}
        diff = abs(u - v)
        if diff > max_abs_err:
            max_abs_err = diff
        if diff > atol + rtol * abs(v):
            outliers += 1
    ratio = outliers / max(1, len(ref_fp64))
    passed = ratio <= max_outlier_ratio
    return {
        "passed": passed,
        "reason": "ok" if passed else "tolerance_exceeded",
        "max_abs_err": max_abs_err,
        "outlier_ratio": ratio,
    }


def compute_spmd_tiling(total_elements, num_cores, ub_tile_cap, elem_bytes=2, align_bytes=32):
    """在 CPU 主机端计算满足统一缓冲字节对齐约束的多核切分与单核分块循环参数。"""
    align_elems = align_bytes // elem_bytes
    aligned_tile = (ub_tile_cap // align_elems) * align_elems
    total_blocks = math.ceil(total_elements / align_elems)
    base_blocks = total_blocks // num_cores
    extra_cores = total_blocks % num_cores
    schedules = []
    offset = 0
    for core_id in range(num_cores):
        blocks = base_blocks + (1 if core_id < extra_cores else 0)
        assigned = min(blocks * align_elems, max(0, total_elements - offset))
        full_tiles = assigned // aligned_tile
        tail_elems = assigned % aligned_tile
        schedules.append({
            "core_id": core_id,
            "global_offset": offset,
            "core_len": assigned,
            "tile_cap": aligned_tile,
            "full_tiles": full_tiles,
            "tail_len": tail_elems,
        })
        offset += assigned
    return schedules


class TQue:
    """模拟 Ascend C 中绑定特定逻辑存储位置且容量固定为 buffer_num 的片上缓冲队列。"""

    def __init__(self, position, buffer_num, tile_cap):
        self.position = position
        self.buffer_num = buffer_num
        self.tile_cap = tile_cap
        self.free_pool = deque([0.0] * tile_cap for _ in range(buffer_num))
        self.ready_fifo = deque()

    def alloc_tensor(self):
        if not self.free_pool:
            raise RuntimeError(f"{self.position} 队列无空闲缓冲块，请检查是否存在未释放张量")
        return self.free_pool.popleft()

    def en_que(self, local_buf):
        self.ready_fifo.append(local_buf)

    def de_que(self):
        if not self.ready_fifo:
            raise RuntimeError(f"{self.position} 队列无就绪数据块，出队与入队次数不匹配")
        return self.ready_fifo.popleft()

    def free_tensor(self, local_buf):
        if len(self.free_pool) >= self.buffer_num:
            raise RuntimeError(f"{self.position} 队列重复释放缓冲块")
        self.free_pool.append(local_buf)


def run_aicore_axpy_pipeline(x_gm, y_gm, z_gm, alpha, sched, buffer_num=2):
    """单个 AI Core 实例通过搬入、计算、搬出三级队列原语执行一段向量乘加计算。"""
    vec_in_x = TQue("VECIN_X", buffer_num, sched["tile_cap"])
    vec_in_y = TQue("VECIN_Y", buffer_num, sched["tile_cap"])
    vec_out_z = TQue("VECOUT_Z", buffer_num, sched["tile_cap"])

    tile_lengths = [sched["tile_cap"]] * sched["full_tiles"]
    if sched["tail_len"] > 0:
        tile_lengths.append(sched["tail_len"])

    cur_off = sched["global_offset"]
    for cur_len in tile_lengths:
        # 第一阶段搬入，申请空闲片上缓冲并由 MTE2 从全局存储搬入分块
        lx = vec_in_x.alloc_tensor()
        ly = vec_in_y.alloc_tensor()
        lx[:cur_len] = x_gm[cur_off : cur_off + cur_len]
        ly[:cur_len] = y_gm[cur_off : cur_off + cur_len]
        vec_in_x.en_que(lx)
        vec_in_y.en_que(ly)

        # 第二阶段计算，从输入队列出队就绪分块，计算完成后立即归还输入缓冲
        rx = vec_in_x.de_que()
        ry = vec_in_y.de_que()
        lz = vec_out_z.alloc_tensor()
        for i in range(cur_len):
            lz[i] = alpha * rx[i] + ry[i]
        vec_out_z.en_que(lz)
        vec_in_x.free_tensor(rx)
        vec_in_y.free_tensor(ry)

        # 第三阶段搬出，从输出队列出队结果分块并由 MTE3 写回全局存储后归还输出缓冲
        rz = vec_out_z.de_que()
        z_gm[cur_off : cur_off + cur_len] = rz[:cur_len]
        vec_out_z.free_tensor(rz)
        cur_off += cur_len

    assert len(vec_in_x.free_pool) == buffer_num and len(vec_out_z.free_pool) == buffer_num


def simulate_pipeline_cycles(num_tiles, t_in, t_comp, t_out, buffer_num=2):
    """计算 MTE2 搬入、Vector 计算与 MTE3 搬出三条硬件队列在给定缓冲深度下的总耗时拍数。"""
    mte2_free = 0
    vec_free = 0
    mte3_free = 0
    in_slot_ready = [0] * buffer_num
    out_slot_ready = [0] * buffer_num
    timeline = []

    for i in range(num_tiles):
        slot = i % buffer_num
        # CopyIn 须等待 MTE2 空闲且目标输入缓冲槽已被前一轮 Compute 释放
        s_in = max(mte2_free, in_slot_ready[slot])
        e_in = s_in + t_in
        mte2_free = e_in

        # Compute 须等待当前分块 CopyIn 入队完成、Vector 空闲且输出缓冲槽已释放
        s_comp = max(e_in, vec_free, out_slot_ready[slot])
        e_comp = s_comp + t_comp
        vec_free = e_comp
        in_slot_ready[slot] = e_comp

        # CopyOut 须等待当前分块 Compute 入队完成且 MTE3 空闲
        s_out = max(e_comp, mte3_free)
        e_out = s_out + t_out
        mte3_free = e_out
        out_slot_ready[slot] = e_out
        timeline.append({"tile": i, "in": (s_in, e_in), "comp": (s_comp, e_comp), "out": (s_out, e_out)})

    return {"total_cycles": mte3_free, "timeline": timeline}
