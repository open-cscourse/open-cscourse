# 高效视频、三维与生成模型

## 残差时间移位模块的零额外开销时序融合
<!-- 大纲 高效视频理解与三维感知 -->

![](fig/tsm_shift.svg){width=64%}

- 直接将二维卷积核扩展为三维立体卷积核会使 $T$ 帧片段总乘加运算量膨胀至单帧网络的 $T \cdot k_t$ 倍，极易受限于片外显存带宽。
- 时间移位模块在残差支路内将小部分通道沿时间轴前移或后移一帧，借后续标准二维卷积在零额外参数与零额外乘加下完成跨帧融合。

## 时间移位模块的离线双向与在线因果实现

::: {.并排 left=55%}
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

- 离线双向模式同时移入过去第 $t-1$ 帧与未来第 $t+1$ 帧的部分通道，适合完整视频片段的高精度动作识别。
- 在线流式场景置 `bidirectional=False` 仅从微小片上缓冲读入上一帧历史通道，消除未来信息泄露并保持单帧级响应延迟。
:::

## 点与体素双分支协同的三维点云感知

![](fig/pvcnn_dual_branch.svg){width=64%}

- 高分辨率稠密体素的存储与算力按 $O(V^3)$ 立方律激增且九成耗费在空白空气区，纯点云网络则因动态近邻搜索引发逾八成随机访存延迟。
- 点与体素双分支架构以无近邻搜索的逐点多层感知机保证 $O(N)$ 顺序合并访存并保留锋利边缘，配合 $32^3$ 低分辨率体素卷积聚合局部邻域。

## 显式三维高斯泼溅与屏幕图块实时光栅化

![](fig/3dgs_tile_raster.svg){width=64%}

- 隐式神经辐射场沿每条像素视线采样逾百点逐一查询多层感知机，单帧高达数亿次稠密网络求值将渲染帧率限制在不足 1 帧每秒。
- 三维高斯泼溅仅在物体表面分配显式椭球原语，投影至 $16 \times 16$ 屏幕图块后在片上共享内存完成深度排序与早停透明度混合，突破百帧每秒。

## 面向交互式局部编辑的空间稀疏增量生成引擎
<!-- 大纲 图像生成的空间稀疏与少步加速 -->

![](fig/sige_sparse_edit.svg){width=64%}

- 交互式草图修改与局部重绘单笔改动通常不足全图面积的 $10\%$，全图重算在未变静态背景上浪费了超过九成算力。
- 空间稀疏增量生成引擎依据线性算子分配律 $Y_{\text{edit}} = Y_{\text{orig}} + W * \Delta X$，仅收集含非零差分的活跃分块执行紧凑卷积并散布累加回原图缓存。

## 分块非零差分收集与稀疏增量卷积实现

::: {.并排 left=55%}
```python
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
```

- 判定活跃分块时需向外扩展半个卷积核宽度的感受野光环，确保跨分块边界的卷积增量无遗漏。
- 在长度 64 的 16 分块序列中修改两个相邻元素仅激活 1 个分块，零数值误差省去 93.75% 的乘加运算。
:::

## 由粗到细下一尺度并行的视觉自回归生成

![](fig/var_next_scale.svg){width=64%}

- 传统光栅扫描将 $16 \times 16$ 二维离散图像词元展平逐个预测，必须串行运行 256 步大模型解码，并行张量单元利用率极低。
- 视觉自回归按尺度由粗到细演进，同一尺度内部开放双向注意力单步并行输出整张残差词元图，跨尺度维持单向因果以全程复用键值缓存。

## 多尺度并行自回归与光栅扫描的步数核算

::: {.并排 left=55%}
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

- 面对 9 级递进尺度至 $16 \times 16$ 目标网格，不可并行的串行主干调用次数从 256 步骤降至 9 步，串行步数缩减 28.44 倍。
- 结合连续潜向量与轻量局部扩散采样头的混合自回归架构进一步消除了离散码本的高频量化损失。
:::

## 扩散模型单步低秩量化与采样步数双维压缩

![](fig/diffusion_dual_accel.svg){width=64%}

- 扩散总延迟满足 $T_{\text{total}} \approx N_{\text{NFE}} \times T_{\text{step}}$，50 步采样叠加双路无分类器引导共需执行 100 次高维去噪主干前向求值。
- 单步侧借高倍压缩自编码器降潜词元并用 16 比特低秩旁路吸收离群值运行 4 比特张量核；步数侧借高阶指数积分与引导一致性蒸馏压至单路 1 至 4 步。

## 三维因果潜空间与流式长视频扩散流水线
<!-- 大纲 时空潜空间与流式长视频生成 -->

![](fig/video_dit_pipeline.svg){width=64%}

- 三维因果变分自编码器采用首帧独立编码与全链路时间因果卷积，以 $4 \times 8 \times 8$ 时空压缩将潜词元规模缩减约 256 倍并支持图文视频统一训练。
- 视频主干融合三维滑窗图块稀疏注意力、跨去噪步调制漂移残差缓存以及因果分块量化键值流式解码，达成亚秒级首帧响应与持续交互生成。

## 三维因果压缩与时空分解注意力的词元对核算

::: {.并排 left=55%}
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

- 在 65 帧 $512 \times 512$ 视频上，三维因果压缩将潜词元降至 17408 个，使全三维自注意力成对交互次数下降近 6 万倍。
- 交替计算同帧空间注意力与跨帧同坐标时间注意力的分解拓扑可在此基础上再省 16.72 倍成对交互开销。
:::

## 邻近去噪步调制漂移判定与深层残差自适应缓存

::: {.并排 left=55%}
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

- 度量首层经时间步调制后的浅层输入累积相对漂移，可低代价预估数十层深层三维注意力的残差变化幅度。
- 在首尾构图与边缘精修剧变区自动重算刷新、在中段平缓去噪区直接复用历史残差缓存，免训练获得约两倍推理加速。
:::
