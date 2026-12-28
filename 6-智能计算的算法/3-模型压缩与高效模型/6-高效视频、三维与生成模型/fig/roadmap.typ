// 6.3.6 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心矛盾横幅
  unit(
    draw, (0.0, 4.55), (13.85, 5.50),
    [*时空维与迭代步扩展带来的算力访存挑战* \ #tiny[二维图像扩展至连续视频帧、三维点云体素及数十步高分辨率迭代生成后，词元数与乘加访存开销激增一至三个数量级]],
    bg: warn.lighten(92%), c: warn,
  )

  // 第一阶段
  rect((0.0, 1.30), (4.30, 4.15), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((2.15, 3.85), [*1. 高效视频与三维感知*])
  unit(draw, (0.18, 2.95), (4.12, 3.58), tiny[时空卷积分解与零参数 TSM \ 关键帧采样与帧差词元合并], new: true)
  unit(draw, (0.18, 2.18), (4.12, 2.81), tiny[点与体素双分支协同 PVCNN \ 兼顾锋利边缘与规整邻域访存])
  unit(draw, (0.18, 1.43), (4.12, 2.04), tiny[鸟瞰图多传感器特征压缩 \ 子流形稀疏卷积与三维高斯泼溅])

  line((4.34, 2.72), (4.72, 2.72), stroke: 1.0pt + accent, mark: arrow(accent))

  // 第二阶段
  rect((4.76, 1.30), (9.09, 4.15), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((6.925, 3.85), [*2. 图像生成双维加速*])
  unit(draw, (4.94, 2.95), (8.91, 3.58), tiny[局部编辑稀疏增量引擎 SIGE \ 仅重算变动掩码分块差分], new: true)
  unit(draw, (4.94, 2.18), (8.91, 2.81), tiny[多尺度下一尺度自回归 VAR \ 骨干剪枝与时间步感知低比特量化])
  unit(draw, (4.94, 1.43), (8.91, 2.04), tiny[高阶求解器 DPM-Solver \ 一致性映射与无分类器引导蒸馏], new: true)

  line((9.13, 2.72), (9.51, 2.72), stroke: 1.0pt + accent, mark: arrow(accent))

  // 第三阶段
  rect((9.55, 1.30), (13.85, 4.15), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((11.70, 3.85), [*3. 时空潜空间视频生成*])
  unit(draw, (9.73, 2.95), (13.67, 3.58), tiny[三维因果 VAE 时空体积压缩 \ 潜词元缩减 256 倍降注意力开销], new: true)
  unit(draw, (9.73, 2.18), (13.67, 2.81), tiny[空间与时间分解及三维块稀疏 \ 邻近去噪步深层特征缓存复用], new: true)
  unit(draw, (9.73, 1.43), (13.67, 2.04), tiny[因果分块自回归扩散与缓存量化 \ 支撑低延迟流式交互视频生成])

  // 向下汇流箭头
  line((2.15, 4.55), (2.15, 4.18), stroke: 0.85pt + ink, mark: arrow(ink))
  line((6.925, 4.55), (6.925, 4.18), stroke: 0.85pt + ink, mark: arrow(ink))
  line((11.70, 4.55), (11.70, 4.18), stroke: 0.85pt + ink, mark: arrow(ink))

  line((2.15, 1.30), (2.15, 0.96), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.925, 1.30), (6.925, 0.96), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.70, 1.30), (11.70, 0.96), stroke: 0.85pt + accent, mark: arrow(accent))

  // 底部跨章衔接横幅
  unit(
    draw, (0.0, 0.0), (13.85, 0.93),
    [*共性算法压缩规律与第 7 章软硬件栈衔接* \ #tiny[挖掘时空局部性、激活差分稀疏与采样轨迹平滑消减算法复杂度，依托第 7 章矩阵单元、稀疏核函数与编译器兑现物理加速]],
    new: true,
  )
})
