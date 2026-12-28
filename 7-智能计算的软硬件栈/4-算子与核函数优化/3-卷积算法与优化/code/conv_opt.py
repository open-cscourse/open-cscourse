"""7.4.3 卷积算法与优化配套教学示意实现（纯 Python 标准库）。

涵盖多通道二维直接卷积、显式 Im2Col 矩阵乘归约、片上即时坐标换算隐式 GEMM、
二维 Winograd F(2x2, 3x3) 快速卷积、零拷贝指针表间接卷积以及非对称 int8 零点抵消微内核。
"""
import math


def conv_out_size(in_size, kernel_size, pad=0, stride=1, dilation=1):
    """按零填充、滑动步幅与膨胀系数计算单维空间方向上的卷积输出长度。"""
    eff_kernel = dilation * (kernel_size - 1) + 1
    return (in_size + 2 * pad - eff_kernel) // stride + 1


def direct_conv2d_nchw(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """采用朴素七重循环计算 NCHW 排布下的多通道二维互相关输出。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    out = [0.0] * (N * Cout * Hout * Wout)
    for n in range(N):
        for co in range(Cout):
            for oh in range(Hout):
                for ow in range(Wout):
                    acc = 0.0
                    for ci in range(Cin):
                        for r in range(Kh):
                            for s in range(Kw):
                                ih = oh * stride + r * dilation - pad
                                iw = ow * stride + s * dilation - pad
                                if 0 <= ih < H and 0 <= iw < W:
                                    x_idx = ((n * Cin + ci) * H + ih) * W + iw
                                    w_idx = ((co * Cin + ci) * Kh + r) * Kw + s
                                    acc += x[x_idx] * w[w_idx]
                    out[((n * Cout + co) * Hout + oh) * Wout + ow] = acc
    return out


def im2col_explicit_gemm(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """在全局缓冲区显式展开滑动窗口列矩阵 Col，再调用通用矩阵乘完成卷积。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    Kg, Ng = Cin * Kh * Kw, N * Hout * Wout
    col_buf = [0.0] * (Kg * Ng)
    for n in range(N):
        for oh in range(Hout):
            for ow in range(Wout):
                ng = (n * Hout + oh) * Wout + ow
                for ci in range(Cin):
                    for r in range(Kh):
                        for s in range(Kw):
                            ih = oh * stride + r * dilation - pad
                            iw = ow * stride + s * dilation - pad
                            if 0 <= ih < H and 0 <= iw < W:
                                kg = (ci * Kh + r) * Kw + s
                                col_buf[kg * Ng + ng] = x[((n * Cin + ci) * H + ih) * W + iw]
    out = [0.0] * (N * Cout * Hout * Wout)
    for co in range(Cout):
        for ng in range(Ng):
            acc = sum(w[co * Kg + kg] * col_buf[kg * Ng + ng] for kg in range(Kg))
            n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
            out[(n * Cout + co) * (Hout * Wout) + sp] = acc
    return out, len(col_buf)


def implicit_im2col_fetch(x, Cin, H, W, Hout, Wout, Kh, Kw, pad, stride, dilation, kg, ng):
    """将线性矩阵乘坐标 (kg, ng) 即时反解为原始输入特征图坐标并完成越界补零读取。"""
    ci, rem = kg // (Kh * Kw), kg % (Kh * Kw)
    r, s = rem // Kw, rem % Kw
    n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
    oh, ow = sp // Wout, sp % Wout
    ih = oh * stride + r * dilation - pad
    iw = ow * stride + s * dilation - pad
    if 0 <= ih < H and 0 <= iw < W:
        return x[((n * Cin + ci) * H + ih) * W + iw]
    return 0.0


def implicit_gemm_conv2d_tile(x, w, out, N, Cin, H, W, Cout, Kh, Kw,
                              pad, stride, dilation, pid_m, pid_n, BM, BN, BK):
    """单个隐式 GEMM 分块程序实例在片上加载阶段即时换算坐标，零全局展开缓冲区。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    M, Ng, Kg = Cout, N * Hout * Wout, Cin * Kh * Kw
    acc = [[0.0] * BN for _ in range(BM)]
    for k0 in range(0, Kg, BK):
        a_tile = [
            [w[(pid_m * BM + i) * Kg + (k0 + p)] if (pid_m * BM + i < M and k0 + p < Kg) else 0.0
             for p in range(BK)]
            for i in range(BM)
        ]
        b_tile = [
            [implicit_im2col_fetch(x, Cin, H, W, Hout, Wout, Kh, Kw, pad, stride, dilation,
                                   k0 + p, pid_n * BN + j)
             if (k0 + p < Kg and pid_n * BN + j < Ng) else 0.0
             for j in range(BN)]
            for p in range(BK)
        ]
        for i in range(BM):
            for j in range(BN):
                acc[i][j] += sum(a_tile[i][p] * b_tile[p][j] for p in range(BK))
    for i in range(BM):
        co = pid_m * BM + i
        for j in range(BN):
            ng = pid_n * BN + j
            if co < M and ng < Ng:
                n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
                out[(n * Cout + co) * (Hout * Wout) + sp] = acc[i][j]


def _g_1d(g0, g1, g2):
    return [g0, 0.5 * (g0 + g1 + g2), 0.5 * (g0 - g1 + g2), g2]


def _bt_1d(d0, d1, d2, d3):
    return [d0 - d2, d1 + d2, d2 - d1, d1 - d3]


def _at_1d(m0, m1, m2, m3):
    return [m0 + m1 + m2, m1 - m2 - m3]


def winograd_transform_input_4x4(d):
    """对 4x4 输入窗口执行 V = B^T d B 二维纯加减变换，在线阶段零通用乘法。"""
    cols = [_bt_1d(d[0][c], d[1][c], d[2][c], d[3][c]) for c in range(4)]
    return [_bt_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(4)]


def winograd_inverse_4x4(m):
    """对 4x4 变换域乘积块执行 Y = A^T M A 二维逆变换，还原 2x2 空间输出子块。"""
    cols = [_at_1d(m[0][c], m[1][c], m[2][c], m[3][c]) for c in range(4)]
    return [_at_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(2)]


def winograd_transform_weight_3x3(g):
    """在离线部署阶段将 3x3 卷积核变换为 4x4 谱权重块 U = G g G^T。"""
    cols = [_g_1d(g[0][c], g[1][c], g[2][c]) for c in range(3)]
    return [_g_1d(cols[0][r], cols[1][r], cols[2][r]) for r in range(4)]


def winograd_conv2d_f2x2_3x3(x, w, N, Cin, H, W, Cout, pad=1):
    """采用二维 Winograd F(2x2, 3x3) 算法计算步幅为 1 的 3x3 多通道卷积并统计在线乘法数。"""
    Hout, Wout = H + 2 * pad - 2, W + 2 * pad - 2
    tiles_h, tiles_w = math.ceil(Hout / 2), math.ceil(Wout / 2)
    num_tiles = N * tiles_h * tiles_w
    # 阶段一甲，离线预计算卷积核谱变换 U[xi][nu][co][ci]
    U = [[[[0.0] * Cin for _ in range(Cout)] for _ in range(4)] for _ in range(4)]
    for co in range(Cout):
        for ci in range(Cin):
            base = (co * Cin + ci) * 9
            g = [[w[base + r * 3 + s] for s in range(3)] for r in range(3)]
            u_tile = winograd_transform_weight_3x3(g)
            for xi in range(4):
                for nu in range(4):
                    U[xi][nu][co][ci] = u_tile[xi][nu]
    # 阶段一乙，按步幅 2 切取 4x4 重叠输入块并做纯加减变换 V[xi][nu][ci][t]
    V = [[[[0.0] * num_tiles for _ in range(Cin)] for _ in range(4)] for _ in range(4)]
    for n in range(N):
        for th in range(tiles_h):
            for tw in range(tiles_w):
                t_idx = (n * tiles_h + th) * tiles_w + tw
                for ci in range(Cin):
                    d = [[0.0] * 4 for _ in range(4)]
                    for r in range(4):
                        for s in range(4):
                            ih, iw = th * 2 + r - pad, tw * 2 + s - pad
                            if 0 <= ih < H and 0 <= iw < W:
                                d[r][s] = x[((n * Cin + ci) * H + ih) * W + iw]
                    v_tile = winograd_transform_input_4x4(d)
                    for xi in range(4):
                        for nu in range(4):
                            V[xi][nu][ci][t_idx] = v_tile[xi][nu]
    # 阶段二，变换域 16 坐标独立批量矩阵乘
    online_muls = 0
    M_dom = [[[[0.0] * num_tiles for _ in range(Cout)] for _ in range(4)] for _ in range(4)]
    for xi in range(4):
        for nu in range(4):
            for co in range(Cout):
                for t_idx in range(num_tiles):
                    acc = 0.0
                    for ci in range(Cin):
                        acc += U[xi][nu][co][ci] * V[xi][nu][ci][t_idx]
                        online_muls += 1
                    M_dom[xi][nu][co][t_idx] = acc
    # 阶段三，输出逆变换并将有效 2x2 子块写回输出张量（支持奇数非整除边界裁剪）
    out = [0.0] * (N * Cout * Hout * Wout)
    for n in range(N):
        for co in range(Cout):
            for th in range(tiles_h):
                for tw in range(tiles_w):
                    t_idx = (n * tiles_h + th) * tiles_w + tw
                    m_tile = [[M_dom[xi][nu][co][t_idx] for nu in range(4)] for xi in range(4)]
                    y_tile = winograd_inverse_4x4(m_tile)
                    for dr in range(2):
                        for ds in range(2):
                            oh, ow = th * 2 + dr, tw * 2 + ds
                            if oh < Hout and ow < Wout:
                                out[((n * Cout + co) * Hout + oh) * Wout + ow] = y_tile[dr][ds]
    return out, online_muls


def build_indirection_table(x_nhwc, zero_vec, N, H, W, Cin, Kh, Kw, pad=0, stride=1, dilation=1):
    """构造零拷贝间接卷积指针表，合法位置指向原地输入切片，越界填充统一指向共享零向量。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    table = []
    for n in range(N):
        for oh in range(Hout):
            for ow in range(Wout):
                for r in range(Kh):
                    for s in range(Kw):
                        ih = oh * stride + r * dilation - pad
                        iw = ow * stride + s * dilation - pad
                        if 0 <= ih < H and 0 <= iw < W:
                            table.append((x_nhwc, ((n * H + ih) * W + iw) * Cin))
                        else:
                            table.append((zero_vec, 0))
    return table


def indirect_conv2d_nhwc(w_ohwi, table, N, Hout, Wout, Cin, Cout, Kh, Kw):
    """执行无越界分支的间接卷积微内核，按指针表流式读取连续通道切片完成点积。"""
    K_sp, Ng = Kh * Kw, N * Hout * Wout
    out_nhwc = [0.0] * (Ng * Cout)
    for out_pos in range(Ng):
        row_ptrs = table[out_pos * K_sp : (out_pos + 1) * K_sp]
        for co in range(Cout):
            w_base, acc = co * K_sp * Cin, 0.0
            for k_idx, (buf, base_off) in enumerate(row_ptrs):
                wk = w_base + k_idx * Cin
                acc += sum(buf[base_off + ci] * w_ohwi[wk + ci] for ci in range(Cin))
            out_nhwc[out_pos * Cout + co] = acc
    return out_nhwc


def precompute_quant_bias_i32(qw_i8, zx, zw=0, orig_bias_i32=0):
    """离线预计算权重行和零点补偿项并折入 32 位整数通道偏置。"""
    K = len(qw_i8)
    weight_sum = sum(qw_i8)
    return orig_bias_i32 - zx * weight_sum + K * zx * zw


def quantized_dot_int8_microkernel(qx_u8, qw_i8, effective_bias_i32, zw=0):
    """在不将 8 位输入拓宽减零点的前提下，用纯 8 位乘加配合预计算偏置还原精确点积。"""
    raw_mac = sum(qx * qw for qx, qw in zip(qx_u8, qw_i8))
    if zw == 0:
        return raw_mac + effective_bias_i32
    return raw_mac - zw * sum(qx_u8) + effective_bias_i32
