"""7.4.4 访存受限核函数与常用算子教学示意实现（纯 Python 标准库）。"""
import math
import struct


def brent_reduction_metrics(n_elements, coarsen_factor):
    """核算线程粗化归约的并发线程数、串行加并行总步数及线程步乘积开销。"""
    num_threads = math.ceil(n_elements / coarsen_factor)
    serial_steps = coarsen_factor - 1
    tree_steps = math.ceil(math.log2(num_threads)) if num_threads > 1 else 0
    total_steps = serial_steps + tree_steps
    thread_step_slots = num_threads * total_steps
    return {
        "num_threads": num_threads,
        "total_steps": total_steps,
        "thread_step_slots": thread_step_slots,
    }


def coarsened_block_reduce(data, block_offset, block_threads, coarsen_c, n_total):
    """模拟单线程块先跨步串行累加、再连续折半共享内存归约与末端线程束洗牌。"""
    smem = [0.0] * block_threads
    for tid in range(block_threads):
        reg_sum = 0.0
        for s in range(coarsen_c):
            idx = block_offset + s * block_threads + tid
            if idx < n_total:
                reg_sum += data[idx]
        smem[tid] = reg_sum
    stride = block_threads // 2
    while stride >= 32:
        for tid in range(stride):
            smem[tid] += smem[tid + stride]
        stride //= 2
    warp_regs = smem[: min(32, block_threads)]
    offset = len(warp_regs) // 2
    while offset >= 1:
        for lane in range(offset):
            warp_regs[lane] += warp_regs[lane + offset]
        offset //= 2
    return warp_regs[0]


def multi_block_coarsened_sum(data, block_threads=64, coarsen_c=4):
    """两级跨线程块归约求和。"""
    n_total = len(data)
    tile_span = block_threads * coarsen_c
    num_blocks = math.ceil(n_total / tile_span)
    partials = [
        coarsened_block_reduce(data, b * tile_span, block_threads, coarsen_c, n_total)
        for b in range(num_blocks)
    ]
    if len(partials) == 1:
        return partials[0]
    next_threads = 1 << math.ceil(math.log2(len(partials)))
    return coarsened_block_reduce(partials, 0, next_threads, 1, len(partials))


def persistent_grid_stride_axpby(alpha, x_buf, beta, y_buf, out_buf, num_sms, blocks_per_sm, block_threads):
    """固定发射常驻线程块，各线程按网格总宽度跨步循环消费任意长度向量。"""
    n_elements = len(x_buf)
    grid_stride = num_sms * blocks_per_sm * block_threads
    for global_tid in range(grid_stride):
        idx = global_tid
        while idx < n_elements:
            out_buf[idx] = alpha * x_buf[idx] + beta * y_buf[idx]
            idx += grid_stride


def naive_oneshot_variance(row):
    """按平方均值减均值平方的单遍公式计算方差，在大偏移输入下易发生灾难性相消。"""
    n = len(row)
    sum_x = sum(row)
    sum_sq = sum(v * v for v in row)
    mean = sum_x / n
    return mean, (sum_sq / n) - (mean * mean)


def welford_online_stats(row):
    """使用 Welford 单遍在线递推同时更新样本计数、运行均值与离差平方和。"""
    count = 0
    mean = 0.0
    m2 = 0.0
    for val in row:
        count += 1
        delta = val - mean
        mean += delta / count
        delta2 = val - mean
        m2 += delta * delta2
    return count, mean, m2 / count


def merge_welford_states(count_a, mean_a, m2_a, count_b, mean_b, m2_b):
    """并行合并两个子序列的 Welford 统计三元组 (count, mean, m2)。"""
    total = count_a + count_b
    if total == 0:
        return 0, 0.0, 0.0
    delta = mean_b - mean_a
    mean = mean_a + delta * (count_b / total)
    m2 = m2_a + m2_b + delta * delta * (count_a * count_b / total)
    return total, mean, m2


def fused_residual_rmsnorm(x_row, res_row, weight, eps=1e-6):
    """片上一次融合残差相加与均方根归一化，同时输出更新后的残差流与归一化激活。"""
    hidden = [x + r for x, r in zip(x_row, res_row)]
    mean_sq = sum(h * h for h in hidden) / len(hidden)
    inv_rms = 1.0 / math.sqrt(mean_sq + eps)
    normed = [h * inv_rms * w for h, w in zip(hidden, weight)]
    return normed, hidden


def fused_swiglu_row(gate_proj, up_proj):
    """片上融合 SiLU 门控激活与逐元素乘法，省去中间激活张量落回片外显存。"""
    out = []
    for g, u in zip(gate_proj, up_proj):
        silu_g = g / (1.0 + math.exp(-g))
        out.append(silu_g * u)
    return out


def streaming_chunked_cross_entropy(hidden, vocab_weights, target_id, chunk_size):
    """分块流式扫描大词表投影权重，不实例化全量对数几率即可精确求出交叉熵损失与隐状态梯度。"""
    vocab_size = len(vocab_weights)
    dim = len(hidden)
    run_max = -float("inf")
    run_denom = 0.0
    weighted_w = [0.0] * dim
    target_logit = 0.0
    for start in range(0, vocab_size, chunk_size):
        end = min(start + chunk_size, vocab_size)
        logits = [
            sum(vocab_weights[v][d] * hidden[d] for d in range(dim))
            for v in range(start, end)
        ]
        chunk_max = max(logits)
        new_max = max(run_max, chunk_max)
        rescale = math.exp(run_max - new_max) if run_max > -float("inf") else 0.0
        exps = [math.exp(z - new_max) for z in logits]
        run_denom = run_denom * rescale + sum(exps)
        for d in range(dim):
            chunk_acc = sum(exps[i] * vocab_weights[start + i][d] for i in range(end - start))
            weighted_w[d] = weighted_w[d] * rescale + chunk_acc
        if start <= target_id < end:
            target_logit = logits[target_id - start]
        run_max = new_max
    loss = run_max + math.log(run_denom) - target_logit
    grad_hidden = [
        (weighted_w[d] / run_denom) - vocab_weights[target_id][d]
        for d in range(dim)
    ]
    return loss, grad_hidden


def pack_uint4_pairs(q_weights):
    """将偶数个 4 比特无符号量化整数两两紧凑打包进单字节数组。"""
    assert len(q_weights) % 2 == 0
    packed = []
    for i in range(0, len(q_weights), 2):
        low = q_weights[i] & 0x0F
        high = (q_weights[i + 1] & 0x0F) << 4
        packed.append(low | high)
    return packed


def fast_fp16_magic_dequant(q4, zero_point=8):
    """利用 IEEE-754 半精度指数偏置魔数 0x6400 在寄存器内无分支还原有符号浮点整数。"""
    fp16_bits = 0x6400 | (q4 & 0x0F)
    val_plus_1024 = struct.unpack("<e", struct.pack("<H", fp16_bits))[0]
    return val_plus_1024 - (1024.0 + zero_point)


def fused_w4a16_matvec_row(packed_row, group_scales, group_size, act_vec, zero_point=8):
    """在矩阵向量乘内层循环中无分支移位解包字节并即时反量化乘累加。"""
    acc = 0.0
    for byte_idx, byte_val in enumerate(packed_row):
        k0 = 2 * byte_idx
        q0 = byte_val & 0x0F
        q1 = (byte_val >> 4) & 0x0F
        s0 = group_scales[k0 // group_size]
        s1 = group_scales[(k0 + 1) // group_size]
        w0 = fast_fp16_magic_dequant(q0, zero_point) * s0
        w1 = fast_fp16_magic_dequant(q1, zero_point) * s1
        acc += w0 * act_vec[k0] + w1 * act_vec[k0 + 1]
    return acc
