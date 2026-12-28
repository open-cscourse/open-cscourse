"""6.3.6 高效视频、三维与生成模型核心机制教学示意实现（纯 Python 标准库）。"""


def temporal_shift_module(frames, fold_div=4, bidirectional=True):
    """沿时间轴对部分通道执行零参数局部移位，输入形状为 [T][C]。"""
    num_t, num_c = len(frames), len(frames[0])
    fold = num_c // fold_div
    out = [list(frame) for frame in frames]
    for t in range(num_t):
        for c in range(fold):
            out[t][c] = frames[t - 1][c] if t > 0 else 0.0
        if bidirectional:
            for c in range(fold, 2 * fold):
                out[t][c] = frames[t + 1][c] if t + 1 < num_t else 0.0
    return out


def framewise_channel_mix(frames, weight):
    """逐帧执行跨通道线性投影（等价于 1x1 二维卷积），混合移位后的时序通道。"""
    return [
        [sum(w * v for w, v in zip(row_w, frame)) for row_w in weight]
        for frame in frames
    ]


def conv1d_stencil3(x, kernel):
    """零填充边界的一维三点空间卷积完整重算基线。"""
    n = len(x)
    out = [0.0] * n
    for i in range(n):
        left = x[i - 1] if i > 0 else 0.0
        right = x[i + 1] if i + 1 < n else 0.0
        out[i] = kernel[0] * left + kernel[1] * x[i] + kernel[2] * right
    return out


def sige_sparse_conv1d_update(orig_x, edited_x, kernel, cached_out, block_size=4, eps=1e-9):
    """仅对包含非零编辑差分的活跃空间分块执行增量卷积并累加回原缓存特征。"""
    n = len(orig_x)
    diff_x = [b - a for a, b in zip(orig_x, edited_x)]
    out = list(cached_out)
    active_blocks, active_macs = 0, 0
    for start in range(0, n, block_size):
        end = min(n, start + block_size)
        if any(abs(diff_x[idx]) > eps for idx in range(max(0, start - 1), min(n, end + 1))):
            active_blocks += 1
            for i in range(start, end):
                dl = diff_x[i - 1] if i > 0 else 0.0
                dr = diff_x[i + 1] if i + 1 < n else 0.0
                out[i] += kernel[0] * dl + kernel[1] * diff_x[i] + kernel[2] * dr
                active_macs += 3
    return out, active_blocks, round(1.0 - active_macs / (3 * n), 4)


def var_multiscale_schedule(scales):
    """对比由粗到细多尺度下一尺度并行解码与传统逐词元光栅扫描的串行步数。"""
    serial_steps_var = len(scales)
    total_multiscale_tokens = sum(s * s for s in scales)
    final_grid_tokens = scales[-1] * scales[-1]
    return {
        "var_steps": serial_steps_var,
        "raster_steps": final_grid_tokens,
        "var_total_tokens": total_multiscale_tokens,
        "step_reduction": round(final_grid_tokens / serial_steps_var, 2),
    }


def video_vae_attention_budget(num_frames, height, width, vae_t=4, vae_hw=8, patch_hw=2):
    """核算三维因果 VAE 时空压缩与时空分解注意力带来的词元数及词元对缩减倍数。"""
    raw_tokens = num_frames * (height // patch_hw) * (width // patch_hw)
    t_lat = 1 + (num_frames - 1) // vae_t
    s_lat = (height // (vae_hw * patch_hw)) * (width // (vae_hw * patch_hw))
    lat_tokens = t_lat * s_lat
    full_3d_pairs = lat_tokens * lat_tokens
    factorized_pairs = t_lat * (s_lat * s_lat) + s_lat * (t_lat * t_lat)
    return {
        "raw_tokens": raw_tokens,
        "lat_tokens": lat_tokens,
        "token_compression": round(raw_tokens / lat_tokens, 2),
        "vae_attn_reduction": round((raw_tokens * raw_tokens) / full_3d_pairs, 1),
        "factorized_saving": round(full_3d_pairs / factorized_pairs, 2),
    }


def adaptive_step_cache_denoise(x_init, mod_inputs, deep_block_fn, rel_thresh=0.08):
    """依据邻近去噪步调制输入的累积相对漂移，动态复用或刷新深层残差特征缓存。"""
    x, cached_res, accum_drift, executed = list(x_init), None, 0.0, 0
    for step, cur_mod in enumerate(mod_inputs):
        if step > 0:
            prev = mod_inputs[step - 1]
            num = sum(abs(a - b) for a, b in zip(cur_mod, prev))
            accum_drift += num / (sum(abs(b) for b in prev) + 1e-12)
        if cached_res is None or accum_drift >= rel_thresh:
            cached_res = deep_block_fn(x, cur_mod)
            accum_drift, executed = 0.0, executed + 1
        x = [u + r for u, r in zip(x, cached_res)]
    skipped = len(mod_inputs) - executed
    return x, executed, skipped, round(len(mod_inputs) / executed, 3)
