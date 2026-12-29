# 算子优化基础与数据布局

## 屋顶线模型与两类算子瓶颈判据

<!-- 大纲 屋顶线模型与开发路线 -->

![](fig/roofline_bottlenecks.svg){width=64%}

算术强度 $I = W / Q$ 度量每搬运 1 字节片外数据支撑的浮点运算次数，平衡拐点 $I_{\text{ridge}} = \Pi_{\text{peak}} / B_{\text{peak}}$（半精度下达 156 FLOP/Byte）切分两类瓶颈。拐点左侧依靠合并访存与片上融合推高 $I$，右侧依靠多级分块、张量化与双缓冲冲刺算力平顶。

## 算术强度核算与输入形状跨区退化

::: {.并排 left=55%}
```python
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
```

半精度向量加法每元素交换 6 字节仅做 1 次加法，算术强度低至 $0.167\text{ FLOP/Byte}$；大批量 $4096^3$ 半精度矩阵乘理想算术强度高达 $1365.3\text{ FLOP/Byte}$，处于深度计算受限区。

大模型自回归解码阶段批量为 1 的矩阵向量乘（$M=1, N=K=4096$）因整张权重矩阵无跨词元复用，算术强度骤降至约 $1.0\text{ FLOP/Byte}$，从计算密集退化为典型的片外带宽受限负载。
:::

## 算子开发的三条工程路线与选型阶梯

![](fig/operator_dev_routes.svg){width=64%}

规整大尺寸矩阵乘与常规卷积优先调用 cuBLAS、cuDNN、CUTLASS 与 CANN 等成熟算子库，直接获取屋顶上限 85% 至 95% 的硬件效率；细粒度逐点激活与单轴归约子图优先交由 TorchInductor、TVM 或 OpenXLA 自动生成融合核函数。唯有经过端到端性能剖析确认距屋顶下界余量显著、且涉及在线代数重排或动态路由的核心热点，才沿 Triton 块级原型向底层 CUDA C++ 或 Ascend C 逐级下沉手写。

## 循环局部性变换的机理与物理边界

<!-- 大纲 局部性分块与延迟隐藏 -->

| 循环变换手段 | 数据局部性或指令级核心收益 | 物理资源硬边界与退化风险 |
| --- | --- | --- |
| 循环重排（interchange） | 令最内层沿步长 1 连续维扫描，兑现缓存行空间局部性 | 无法缩减跨外层迭代的大张量活跃工作集总体积 |
| 循环拆分与分块（tiling） | 将重用距离压缩至片上 SRAM 容量阈值以内，成倍削减片外流量 | 块过小损伤复用与向量宽度，块过大超片上配额或触发寄存器溢出 |
| 循环展开（unrolling） | 摊薄分支计数开销，暴露指令级并行以掩盖算术流水延迟 | 过度展开急剧推高存活寄存器占用并撑破指令缓存容量 |
| 硬件张量化与内联指令 | 将定长内层微循环整体替换为二维或三维高吞吐矩阵原语 | 依赖严格的地址对齐与分形布局，无法弥补外层片外带宽失配 |

唯有当同块数据两次访问间穿插的互异块数（重用距离）严格小于片上存储容量时，时间复用才能转化为高速缓存命中。一切底层指令微调均以宏观分块消除容量失效为前提。

## 二维可分离滤波的分块片上融合数据流

![](fig/separable_filter_tiling.svg){width=64%}

将 $K \times K$ 秩 1 二维滤波核外积分解为横向 $1 \times K$ 与纵向 $K \times 1$ 两步后，在 $1024 \times 1024, K = 5$ 单精度图像上可将总浮点运算量削减近六成，但两遍未融合实现须将 4.21 MB 中间特征图 `tmp` 写回并重读片外 HBM，令片外流量翻倍至 16.84 MB。改用 $32 \times 32$ 分块片上融合后，单块含光环输入与横向暂存仅占 9.56 KiB 片上 SRAM，彻底省去中间图落盘并将片外总流量削减 43.6% 至 9.50 MB。

## 二维可分离滤波的分块片上融合实现

::: {.并排 left=55%}
```python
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
```

每个输出子块在外围多加载 $K - 1$ 行与 $K - 1$ 列光环区域像素，先在片上暂存数组 `sram_horiz` 内算出 $(th + K - 1) \times tw$ 个横向滤波值。

纵向滤波紧接着原地消费 `sram_horiz` 并仅向全局内存写回 $th \times tw$ 最终结果，在 $37 \times 43$ 等非整除边界尺寸上与直接二维卷积的误差低于 $10^{-12}$。
:::

## 硬件张量化与乒乓双缓冲延迟隐藏

![](fig/pingpong_double_buffer.svg){width=64%}

现代 GPU 张量核心与专用加速器 Cube 单元承载了全芯片逾九成的半精度与低比特算力，张量化将分块后的定长内层微循环整体映射为单条硬件矩阵乘累加原语。配合独立异步 DMA 引擎开辟物理隔离的 `buf0` 与 `buf1` 实施乒乓双缓冲流水，即可在矩阵单元消费当前分块的同时并行预取下一分块，消除单缓冲下的交替等待空泡。

## 乒乓双缓冲流水的离散事件周期核算

::: {.并排 left=55%}
```python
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
```

乒乓双缓冲将 $N$ 个分块的总周期从单缓冲串行的 $N(t_{\text{load}} + t_{\text{comp}})$ 压缩为 $t_{\text{load}} + (N - 1)\max(t_{\text{load}}, t_{\text{comp}}) + t_{\text{comp}}$。

在 $N = 8, t_{\text{load}} = 100, t_{\text{comp}} = 120$ 场景下，总耗时由 1760 拍降至 1060 拍（加速 1.66 倍），高延迟场景还可推广为 3 至 5 级环形软件预取（`num_stages`）。
:::

## 四维特征图的物理排布与硬件分形格式

<!-- 大纲 特征图排布与布局代数 -->

![](fig/feature_map_layouts.svg){width=64%}

NCHW 保持同通道二维空间平面连续，利于单通道池化但跨通道步长达 $H \times W$；NHWC 令同像素全通道紧挨，利于跨通道宽向量点积，但在极小通道时失去 16 字节对齐、在极大通道时拉远空间邻域。分形分块格式 NC1HWC0（NCHWc）将通道拆为 $(C_1, C_0)$，最内层固定打包 $C_0$ 个通道对齐向量与矩阵单元位宽，外层紧接空间邻域像素。

## 层次化形状步长布局代数与分块视图

![](fig/hierarchical_layout_algebra.svg){width=64%}

形状步长布局代数 $L = (S, D)$ 以结构同构的嵌套元组对统一刻画张量分块与视图变换，对层次坐标直接求叶子内积 $\sum i_m d_m$ 即可一步得出物理偏移。相邻慢快轴满足 $d_{\text{left}} = s_{\text{right}} \cdot d_{\text{right}}$ 时可在编译期合并化简以自动推导最大安全向量加载宽度，而在多卡设备轴上赋零步长则无需特殊语法即可表达跨设备广播复制。

## 层次化布局求值与连续维合并化简实现

::: {.并排 left=55%}
```python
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
```

对 $4 \times 8$ 行主序矩阵构造 $2 \times 4$ 分块视图 `Layout(((2, 2), (2, 4)), ((16, 4), (8, 1)))` 后，任意块间与块内坐标的求值结果均与原始偏移 $8 R + C$ 严格一致。

调用 `coalesce_row_major` 时，未交换块内外轴的拆分布局可折叠回 `(32,) : (1,)`，而分块视图保留最内维步长 1 与宽度 4，直接指示 4 元素宽向量加载边界。
:::

## 共享内存异或混洗消除存储体冲突

![](fig/xor_swizzle_banks.svg){width=64%}

片上共享内存按 32 个 4 字节字存储体轮流编址，朴素行主序 $32 \times 32$ 分块在按列读取时 32 条线程同撞同一存储体触发 32 路冲突，而传统行末填充 1 字既浪费 SRAM 容量又破坏奇数行的 16 字节向量对齐边界。参数化异或混洗 $\operatorname{Swizzle}_{B, M, S}$ 保持最低 $M$ 位不动以守护 $2^M$ 字向量微块对齐，并用高位行号异或置换存储体列块位域，以零空间开销实现行列双向无冲突访存。

## 参数化异或混洗与存储体冲突路数检测

::: {.并排 left=55%}
```python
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
```

当 $S \ge B$ 时高低位域互不重叠，$\operatorname{Swizzle}_{B, M, S}$ 在分块地址空间上构成严格的对合双射，两次施加同一异或运算即可精确还原逻辑偏移。

在 $32 \times 32$ 标量块上施加 $\operatorname{Swizzle}_{5, 0, 5}$ 可将 32 路列读取冲突降至 1 路，在 8 行 $\times$ 32 字块做 128 位四字向量列加载时施加 $\operatorname{Swizzle}_{3, 2, 3}$ 可将 8 路冲突降至 1 路并保持 16 字节对齐。
:::
