// 6.3.6 视频生成三维因果潜空间压缩与邻近去噪步特征缓存流水图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 阶段 1 三维因果 VAE 压缩
  rect((0.0, 0.85), (3.40, 5.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((1.70, 4.78), [*1. 三维因果 VAE*])
  unit(draw, (0.18, 3.68), (3.22, 4.42), tiny[像素视频输入 \ $(1 + T) times H times W$], bg: white)
  line((1.70, 3.66), (1.70, 3.32), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.18, 2.22), (3.22, 3.30), tiny[首帧独立保图像兼容 \ 后续帧 $4 times 8 times 8$ \ 时空因果卷积下采样], new: true)
  unit(draw, (0.18, 1.05), (3.22, 2.00), tiny[潜词元数缩减 256 倍 \ 全注意力对数降 $256^2$ 倍], bg: okcol.lighten(90%), c: okcol)

  line((3.43, 2.97), (3.81, 2.97), stroke: 0.95pt + accent, mark: arrow(accent))

  // 阶段 2 潜空间视频 DiT 与跨步特征缓存
  rect((3.83, 0.85), (10.05, 5.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((6.94, 4.78), [*2. 视频 DiT 与邻近时间步特征缓存*])

  unit(
    draw, (4.01, 2.68), (6.78, 4.42),
    tiny[*基准去噪步 $t_k$* \ 执行完整时空注意力 \ 与深层前馈网络块 \ 缓存深层残差 $F(t_k)$],
    bg: white,
  )
  line((6.80, 3.55), (7.12, 3.55), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(
    draw, (7.14, 2.68), (9.87, 4.42),
    tiny[*邻近去噪步 $t_(k-1)$* \ 测算调制输入漂移 \ 若累积漂移 $delta < tau$ \ 跳过深层复用 $F(t_k)$],
    new: true,
  )

  unit(
    draw, (4.01, 1.05), (9.87, 2.42),
    tiny[*单步注意力拓扑协同轻量化* \ 空间与时间分解注意力或三维滑动分块稀疏注意力 \ 替代二次方复杂度的全三维稠密注意力],
    bg: white,
  )

  line((10.08, 2.97), (10.46, 2.97), stroke: 0.95pt + accent, mark: arrow(accent))

  // 阶段 3 因果分块流式生成
  rect((10.48, 0.85), (13.85, 5.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((12.165, 4.78), [*3. 流式分块输出*])
  unit(draw, (10.66, 3.38), (13.67, 4.42), tiny[因果分块自回归扩散 \ 历史块键值缓存量化], new: true)
  line((12.165, 3.36), (12.165, 3.02), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (10.66, 2.02), (13.67, 3.00), tiny[三维因果 VAE 解码 \ 无需等待未来视频块], bg: white)
  unit(draw, (10.66, 1.05), (13.67, 1.82), tiny[实现低首帧延迟与 \ 实时交互长视频生成], bg: okcol.lighten(90%), c: okcol)

  // 底部总括条
  unit(
    draw, (0.0, 0.0), (13.85, 0.65),
    tiny[三维潜空间降维、单步稀疏注意力与跨去噪步残差缓存三层叠加，将长视频生成开销拉回实用算力边界],
    new: true,
  )
})
