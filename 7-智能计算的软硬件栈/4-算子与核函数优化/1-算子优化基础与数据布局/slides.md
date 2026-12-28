# 算子优化基础与数据布局

## 本节逻辑脉络与核心问题

<!-- 大纲 屋顶线模型与开发选型 -->

![](fig/roadmap.svg){width=74%}

围绕峰值算力与片外带宽悬殊的矛盾，本节依次建立屋顶线瓶颈标尺、局部性分块与双缓冲延迟隐藏机制，以及形状步长异或布局代数。

## 屋顶线模型与三条算子开发路线

![](fig/roofline_routes.svg){width=74%}

平衡拐点 $I_{\text{ridge}} = \Pi_{\text{peak}} / B_{\text{peak}}$ 划分出访存受限与计算受限两类瓶颈；工程开发应优先调库与编译融合，仅对关键热点手写核函数。

## 算术强度与理论耗时下界核算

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

大批量矩阵乘算术强度远超拐点，而逐元素运算与单步解码矩阵向量乘均深陷带宽斜坡区，主攻方向在于合并访存与跨算子片上融合。

## 循环变换的局部性机理与收益边界

<!-- 大纲 数据局部性与延迟隐藏 -->

| 循环优化手段 | 核心局部性或指令级收益 | 物理资源硬边界与退化风险 |
| --- | --- | --- |
| 循环重排（interchange） | 使最内层循环沿步长为 `1` 的连续维推进，发挥空间局部性 | 无法缩减跨外层迭代的大张量工作集总体积 |
| 循环拆分与分块（tiling） | 将重用距离压缩至片上缓存容量阈值以内，成倍削减片外流量 | 块过小损伤复用与向量宽度，块过大超片上容量或触发寄存器溢出 |
| 循环展开（unrolling） | 摊薄分支计数开销，暴露指令级并行以掩盖算术流水延迟 | 过度展开推高活跃寄存器压力并超出指令缓存容量 |
| 硬件张量化与内联指令 | 将内层定长微循环映射为高吞吐二维矩阵指令或宽向量加载 | 依赖严格的内存对齐与分形布局，无法弥补外层片外带宽瓶颈 |

一切底层指令微调均以宏观数据局部性优化到位为前提，核心目标是把活跃工作集的重用距离控制在片上高速存储容量之内。

## 可分离滤波片上融合与乒乓双缓冲

![](fig/tiling_double_buffer.svg){width=73%}

分块片上融合把可分离滤波横向暂存块保留在共享内存内，同时削减近六成算术量与逾四成片外流量；乒乓双缓冲则让搬运与计算交替重叠。

## 乒乓双缓冲流水的离散事件周期模拟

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

双缓冲将 $N$ 个分块总耗时从 $N(t_{\text{load}} + t_{\text{comp}})$ 压缩至 $t_{\text{load}} + (N - 1)\max(t_{\text{load}}, t_{\text{comp}}) + t_{\text{comp}}$，把中间搬运延迟隐藏在计算背后。

## 特征图 NCHW、NHWC 与分形分块排布

<!-- 大纲 特征图排布与布局代数 -->

![](fig/tensor_layouts.svg){width=73%}

`NCHW` 利于单通道空间滑窗，`NHWC` 利于跨通道向量化点积，分形排布 `NC1HWC0` 在最内层固定打包 $C_0$ 个通道以兼顾硬件对齐与空间局部性。

## 层次化形状步长布局代数与异或交错

![](fig/layout_algebra_swizzle.svg){width=74%}

嵌套元组布局 $L = (S, D)$ 统一表达多级分块、连续化简与零步长多卡复制；复合参数化按位异或变换后无需额外填充即可消除存储体冲突。

## 布局代数求值与共享内存无冲突地址变换

::: {.并排 left=50%}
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
```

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
:::

同构元组内积将任意分块坐标统一映射为线性偏移，$\text{Swizzle}_{B,M,S}$ 保留最低 $M$ 位向量连续对齐并将 `32` 路列访问冲突降至 `1` 路。
