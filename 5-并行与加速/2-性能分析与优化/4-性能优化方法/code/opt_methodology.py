"""5.2.4 性能优化方法配套教学代码，涵盖五步闭环核算、批处理分摊与成对欧氏距离阶梯优化。"""


def evaluate_opt_step(segment_ms, hotspot, local_k, slo_ms, max_err=0.0, tol=1e-10):
    """按五步闭环核算局部提速后的阿姆达尔全局加速比、等价门禁、新瓶颈与达标状态。"""
    old_total = sum(segment_ms.values())
    f_hot = segment_ms[hotspot] / old_total
    global_speedup = 1.0 / ((1.0 - f_hot) + f_hot / local_k)
    updated = dict(segment_ms)
    updated[hotspot] = segment_ms[hotspot] / local_k
    new_total = sum(updated.values())
    next_bottleneck = max(updated, key=lambda name: updated[name])
    is_valid = max_err <= tol
    return {"f_hot": round(f_hot, 4), "speedup": round(global_speedup, 4),
            "new_total_ms": round(new_total, 3), "next_bottleneck": next_bottleneck,
            "valid": is_valid, "meets_slo": is_valid and (new_total <= slo_ms)}


def amortized_batch_metrics(batch_size, t0_us, item_us):
    """核算批处理分摊固定启动开销后的单项均摊耗时、临界半峰值批量与峰值吞吐占比。"""
    b_half = t0_us / item_us
    total_us = t0_us + batch_size * item_us
    per_item_us = total_us / batch_size
    peak_ratio = batch_size / (batch_size + b_half)
    return {"b_half": round(b_half, 2), "total_us": round(total_us, 2),
            "per_item_us": round(per_item_us, 4), "peak_ratio": round(peak_ratio, 4)}


def sqdist_v0_naive(mat_x, mat_y):
    """基线 V0 朴素三重循环与通用浮点幂运算求解成对平方欧氏距离矩阵。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    dist = [[0.0] * n for _ in range(m)]
    for i in range(m):
        for j in range(n):
            acc = 0.0
            for d in range(k):
                acc += pow(mat_x[i][d] - mat_y[j][d], 2.0)
            dist[i][j] = acc
    return dist


def sqdist_v1_rowbatch(mat_x, mat_y):
    """一阶 V1 模拟逐行数组批处理与乘方强度削减，同时统计物化临时数组读写元素总数。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    dist = [[0.0] * n for _ in range(m)]
    dram_elems = 0
    for i in range(m):
        xi = mat_x[i]
        diff_i = [[xi[d] - mat_y[j][d] for d in range(k)] for j in range(n)]
        dram_elems += 2 * n * k  # 读 Y 矩阵一次，写临时差值矩阵 diff_i 一次
        sq_i = [[row[d] * row[d] for d in range(k)] for row in diff_i]
        dram_elems += 2 * n * k  # 读 diff_i 一次，写临时平方矩阵 sq_i 一次
        dist[i] = [sum(row) for row in sq_i]
        dram_elems += n * k      # 读 sq_i 归约求和
    return dist, dram_elems


def sqdist_v2_algebraic(mat_x, mat_y):
    """二阶 V2 预计算行平方范数并借代数恒等变换规约为流式内积，消除临时二维大数组。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    u_norm = [sum(v * v for v in row) for row in mat_x]
    v_norm = [sum(v * v for v in row) for row in mat_y]
    dist = [[0.0] * n for _ in range(m)]
    for i in range(m):
        xi, ui, row_out = mat_x[i], u_norm[i], dist[i]
        for j in range(n):
            yj = mat_y[j]
            dot_ij = 0.0
            for d in range(k):
                dot_ij += xi[d] * yj[d]
            val = ui + v_norm[j] - 2.0 * dot_ij
            row_out[j] = val if val > 0.0 else 0.0
    return dist


def sqdist_v3_tiled(mat_x, mat_y, block_size=16):
    """三阶 V3 二维缓存分块与连续子块打包内积，在分块驻留片上期间融合完成距离写回。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    u_norm = [sum(v * v for v in row) for row in mat_x]
    v_norm = [sum(v * v for v in row) for row in mat_y]
    dist = [[0.0] * n for _ in range(m)]
    b = block_size
    for i0 in range(0, m, b):
        ib = min(b, m - i0)
        for j0 in range(0, n, b):
            jb = min(b, n - j0)
            g_tile = [[0.0] * jb for _ in range(ib)]
            for d0 in range(0, k, b):
                db = min(b, k - d0)
                x_pack = [mat_x[i0 + ii][d0:d0 + db] for ii in range(ib)]
                y_pack = [mat_y[j0 + jj][d0:d0 + db] for jj in range(jb)]
                for ii in range(ib):
                    x_row, g_row = x_pack[ii], g_tile[ii]
                    for jj in range(jb):
                        y_row = y_pack[jj]
                        s = g_row[jj]
                        for dd in range(db):
                            s += x_row[dd] * y_row[dd]
                        g_row[jj] = s
            for ii in range(ib):
                ui = u_norm[i0 + ii]
                for jj in range(jb):
                    val = ui + v_norm[j0 + jj] - 2.0 * g_tile[ii][jj]
                    dist[i0 + ii][j0 + jj] = val if val > 0.0 else 0.0
    return dist


def account_sqdist_roofline(m, n, k, tile_b, elem_bytes=8):
    """核算成对距离矩阵在 V1 至 V4 各阶段的工作量、主存流量、计算强度与理论硬件上界。"""
    w_v1, q_v1 = 3.0 * m * n * k, float(m * 5 * n * k * elem_bytes)
    w_alg = 2.0 * m * n * k + 2.0 * (m + n) * k + 3.0 * m * n
    q_v2 = float((m * n * k + (m + n) * k + m * k + m * n) * elem_bytes)
    tiles, k_steps = (m // tile_b) * (n // tile_b), k // tile_b
    q_v3 = float((m + n) * k * elem_bytes + tiles * (2 * k_steps + 1) * tile_b * tile_b * elem_bytes)
    i1, i2, i3 = w_v1 / q_v1, w_alg / q_v2, w_alg / q_v3
    def pack(w, q, ii, ceil):
        return {"w_gflop": round(w / 1e9, 4), "q_gb": round(q / 1e9, 4),
                "intensity": round(ii, 3), "ceil_gflops": round(ceil, 3)}
    return {"V1": pack(w_v1, q_v1, i1, min(12.0, i1 * 25.0)),
            "V2": pack(w_alg, q_v2, i2, min(12.0, i2 * 25.0)),
            "V3": pack(w_alg, q_v3, i3, min(12.0, i3 * 25.0)),
            "V4": pack(w_alg, q_v3, i3, min(1500.0, i3 * 100.0))}
