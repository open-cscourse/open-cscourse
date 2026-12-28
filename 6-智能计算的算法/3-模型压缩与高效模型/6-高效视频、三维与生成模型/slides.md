# 高效视频、三维与生成模型

## 本节逻辑脉络与核心问题

<!-- 大纲 高效视频理解与三维感知 -->

![](fig/roadmap.svg){width=74%}

二维视觉扩展至连续视频帧、三维几何空间与多步迭代生成后开销激增。本节依次剖析时空感知降维、图像生成双维加速与长视频潜空间流式生成。

## 零参数时间移位 TSM 与点体素双分支感知 PVCNN

![](fig/tsm_pvcnn.svg){width=74%}

TSM 在残差支路沿时间轴平移小部分通道，借后续二维卷积零额外算力融合时序；PVCNN 以逐点感知机保锋利边缘，配合低分辨率体素卷积消除随机访存。

## 时间移位模块的离线双向与在线因果实现

```python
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
```

离线模式双向移入过去与未来帧通道，在线流式模式置 `bidirectional=False` 仅移入上一帧历史缓存，杜绝未来信息泄露并维持单帧级低延迟。

## 图像生成模型的单步空间压缩与采样步数蒸馏

<!-- 大纲 高效图像生成双维加速 -->

![](fig/gen_dual_accel.svg){width=72%}

单步侧依托局部编辑稀疏增量引擎 SIGE、深度压缩自编码器与低秩吸收 4 比特量化；步数侧借 DPM-Solver、引导蒸馏与一致性映射压至单路 1 至 4 步。

## 由粗到细多尺度下一尺度视觉自回归生成 VAR

```python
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
```

传统光栅扫描自回归逐词元串行解码 $16 \times 16$ 网格需 256 步；VAR 在尺度间维持因果键值缓存、同一尺度内整图并行预测，仅需约 10 步即可完成生成。

## 三维因果潜空间压缩与长视频扩散生成流水线

<!-- 大纲 时空潜空间与高效长视频生成 -->

![](fig/video_gen_pipeline.svg){width=74%}

三维因果 VAE 首帧独立并执行 $4 \times 8 \times 8$ 时空压缩，配合时空稀疏注意力、跨去噪步残差缓存及因果分块自回归扩散支撑高分辨率与流式交互生成。

## 三维因果 VAE 与时空分解注意力的词元对缩减

```python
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
```

在 65 帧 $512 \times 512$ 视频上，三维因果 VAE 将潜词元压至 17408 个、全三维注意力词元对缩减近 6 万倍，时空分解注意力可再降逾 16 倍交互对数。

## 邻近去噪步调制漂移判定与深层残差复用缓存

```python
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
```

利用入口时间步调制输入的累积相对漂移预估深层变化，在首尾剧变区自动刷新、中段平缓区跳过深层复用残差缓存，免训练获得近两倍生成加速。
