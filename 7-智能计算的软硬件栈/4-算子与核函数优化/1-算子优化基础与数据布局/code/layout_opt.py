"""7.4.1 算子优化基础与数据布局教学示意代码（仅依赖 Python 标准库）。"""
import math


def roofline_classify(flops, bytes_moved, peak_flops_per_sec, peak_bw_bytes_per_sec):
    """按屋顶线模型核算算术强度、硬件平衡拐点、瓶颈类别与理论最短耗时。"""
    ai = flops / bytes_moved
    ridge_ai = peak_flops_per_sec / peak_bw_bytes_per_sec
    attainable_flops = min(peak_flops_per_sec, ai * peak_bw_bytes_per_sec)
    min_time_sec = max(flops / peak_flops_per_sec, bytes_moved / peak_bw_bytes_per_sec)
    bound = "memory-bound" if ai < ridge_ai else "compute-bound"
    return {
        "arithmetic_intensity": ai,
        "ridge_point": ridge_ai,
        "bottleneck": bound,
        "attainable_flops_per_sec": attainable_flops,
        "min_time_sec": min_time_sec,
    }


def separable_filter_metrics(H, W, K, tile_h=32, tile_w=32, elem_bytes=4):
    """定量对比二维直接卷积、两遍未融合可分离滤波与分块片上融合的运算量及片外访存字节数。"""
    in_h, in_w = H + K - 1, W + K - 1
    direct_flops = 2 * H * W * K * K
    direct_min_bytes = (in_h * in_w + H * W) * elem_bytes

    # 两遍未融合方案须把 (H + K - 1) x W 的横向滤波中间特征图完整写回片外显存再重新读出
    unfused_flops = 2 * K * (in_h * W + H * W)
    unfused_dram_bytes = (in_h * in_w + 2 * in_h * W + H * W) * elem_bytes

    # 分块片上融合方案按 tile_h x tile_w 切分输出，横向中间结果驻留片上共享内存
    fused_dram_read = 0
    fused_flops = 0
    for r0 in range(0, H, tile_h):
        th = min(tile_h, H - r0)
        for c0 in range(0, W, tile_w):
            tw = min(tile_w, W - c0)
            fused_dram_read += (th + K - 1) * (tw + K - 1)
            fused_flops += 2 * K * ((th + K - 1) * tw + th * tw)
    fused_dram_bytes = (fused_dram_read + H * W) * elem_bytes
    tile_sram_bytes = ((tile_h + K - 1) * (tile_w + K - 1) + (tile_h + K - 1) * tile_w) * elem_bytes

    return {
        "direct_2d": {"flops": direct_flops, "ideal_dram_bytes": direct_min_bytes},
        "unfused_two_pass": {"flops": unfused_flops, "dram_bytes": unfused_dram_bytes},
        "tiled_fused": {
            "flops": fused_flops,
            "dram_bytes": fused_dram_bytes,
            "tile_sram_bytes": tile_sram_bytes,
        },
    }


def tiled_separable_conv2d(img, v_kernel, h_kernel, tile_h=16, tile_w=16):
    """分块片上融合执行二维可分离滤波，输入尺寸为 (H + K - 1) x (W + K - 1)，输出尺寸为 H x W。"""
    K = len(v_kernel)
    H = len(img) - K + 1
    W = len(img[0]) - K + 1
    out = [[0.0] * W for _ in range(H)]
    for r0 in range(0, H, tile_h):
        th = min(tile_h, H - r0)
        for c0 in range(0, W, tile_w):
            tw = min(tile_w, W - c0)
            # 第一步在片上暂存块内完成横向一维滤波，尺寸为 (th + K - 1) x tw
            sram_horiz = [[0.0] * tw for _ in range(th + K - 1)]
            for tr in range(th + K - 1):
                row_slice = img[r0 + tr]
                for tc in range(tw):
                    acc = 0.0
                    for kc in range(K):
                        acc += row_slice[c0 + tc + kc] * h_kernel[kc]
                    sram_horiz[tr][tc] = acc
            # 第二步直接消费片上暂存块完成纵向一维滤波并写回输出分块
            for tr in range(th):
                for tc in range(tw):
                    acc = 0.0
                    for kr in range(K):
                        acc += sram_horiz[tr + kr][tc] * v_kernel[kr]
                    out[r0 + tr][c0 + tc] = acc
    return out


def pipeline_cycles(num_tiles, load_cycles, compute_cycles, double_buffer=True):
    """模拟独立搬运引擎与计算单元在单缓冲串行或乒乓双缓冲流水下的总完成周期数。"""
    num_bufs = 2 if double_buffer else 1
    buf_free_at = [0] * num_bufs
    dma_free_at, comp_free_at = 0, 0
    for tile_idx in range(num_tiles):
        slot = tile_idx % num_bufs
        load_end = max(dma_free_at, buf_free_at[slot]) + load_cycles
        dma_free_at = load_end
        comp_end = max(comp_free_at, load_end) + compute_cycles
        comp_free_at = buf_free_at[slot] = comp_end
    return comp_free_at


def _prod(shape):
    if isinstance(shape, int):
        return shape
    total = 1
    for sub in shape:
        total *= _prod(sub)
    return total


def _crd2offset(coord, shape, stride):
    if isinstance(shape, int):
        if not (0 <= coord < shape):
            raise IndexError(f"coordinate {coord} out of bounds for extent {shape}")
        return coord * stride
    return sum(_crd2offset(c, s, d) for c, s, d in zip(coord, shape, stride))


def _flatten_leaves(shape, stride):
    if isinstance(shape, int):
        return [(shape, stride)]
    leaves = []
    for s, d in zip(shape, stride):
        leaves.extend(_flatten_leaves(s, d))
    return leaves


class Layout:
    """支持层次化嵌套元组的形状与步长布局代数模型 L = (S, D)。"""

    def __init__(self, shape, stride):
        self.shape = shape
        self.stride = stride

    def size(self):
        return _prod(self.shape)

    def __call__(self, coord):
        """将与形状同构的多维或层次化逻辑坐标映射为一维物理偏移量。"""
        return _crd2offset(coord, self.shape, self.stride)

    def coalesce_row_major(self):
        """沿右起最快变化维合并物理内存中紧邻连续的相邻子维度。"""
        leaves = [(s, d) for s, d in _flatten_leaves(self.shape, self.stride) if s > 1]
        if not leaves:
            return Layout((1,), (0,))
        merged = [leaves[-1]]
        for s_left, d_left in reversed(leaves[:-1]):
            s_right, d_right = merged[-1]
            if d_left == s_right * d_right:
                merged[-1] = (s_left * s_right, d_right)
            else:
                merged.append((s_left, d_left))
        merged.reverse()
        return Layout(tuple(s for s, _ in merged), tuple(d for _, d in merged))


def make_feature_layouts(N, C, H, W, c0=16):
    """构造四维特征图的 NCHW、NHWC 以及通道分形分块 NC1HWC0 布局对象。"""
    if C % c0 != 0:
        raise ValueError("C must be divisible by c0 for unpadded NC1HWC0 layout")
    c1 = C // c0
    nchw = Layout((N, C, H, W), (C * H * W, H * W, W, 1))
    nhwc = Layout((N, H, W, C), (H * W * C, W * C, C, 1))
    # NC1HWC0 将通道轴 C 拆为 (C1, C0)，最内层连续存放 C0 个通道，外层保留 H x W 空间连续跨步
    nc1hwc0 = Layout((N, c1, H, W, c0), (C * H * W, H * W * c0, W * c0, c0, 1))
    return nchw, nhwc, nc1hwc0


def swizzle_offset(offset, b_bits, m_base, s_shift):
    """按位异或交错变换 Swizzle(B, M, S)，保持最低 M 位连续并置换存储体位域。"""
    bit_mask = ((1 << b_bits) - 1) << m_base
    return offset ^ ((offset >> s_shift) & bit_mask)


def max_bank_conflict_ways(word_offsets, num_banks=32):
    """统计一组并发共享内存字地址落入同一存储体的最大冲突路数。"""
    counts = {}
    for addr in word_offsets:
        bank = addr % num_banks
        counts[bank] = counts.get(bank, 0) + 1
    return max(counts.values())
