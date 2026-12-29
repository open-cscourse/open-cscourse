#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 阶段 1：IVF 粗聚类桶剪枝
  rect((0.0, 0.0), (5.2, 6.9), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((2.6, 6.35), title-txt(blue-s)[1. 粗聚类桶剪枝（IVF）])

  rbox(draw, (0.4, 4.6), (4.8, 5.7), [查询向量 $q$（768 维）], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (0.4, 2.55), (4.8, 3.9), [仅探测最近 `nprobe` 桶], fill: green-f, stroke-col: green-s)
  rbox(draw, (0.4, 0.45), (4.8, 1.8), [跳过其余无关聚类桶], fill: white, stroke-col: gray-s)
  line((2.6, 4.6), (2.6, 3.9), stroke: 0.9pt + blue-s, mark: arr(blue-s))

  // 阶段 2：PQ 子空间码本压缩
  rect((5.9, 0.0), (11.3, 6.9), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((8.6, 6.35), title-txt(orange-s)[2. 乘积量化压缩（PQ）])

  rbox(draw, (6.3, 4.6), (10.9, 5.7), [切分 $M = 48$ 段子向量], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (6.3, 2.55), (10.9, 3.9), [各段映射 256 质心码本], fill: white, stroke-col: orange-s)
  rbox(draw, (6.3, 0.45), (10.9, 1.9), [压缩为 48 B 紧凑码串\ 内存占用缩减 64 倍], fill: orange-f, stroke-col: orange-s)
  line((8.6, 4.6), (8.6, 3.9), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((8.6, 2.55), (8.6, 1.9), stroke: 0.9pt + orange-s, mark: arr(orange-s))

  // 阶段 3：ADC 非对称查表
  rect((12.0, 0.0), (17.3, 6.9), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((14.65, 6.35), title-txt(green-s)[3. 非对称查表（ADC）])

  rbox(draw, (12.4, 4.6), (16.9, 5.7), [预算 $48 times 256$ 距离表], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (12.4, 2.55), (16.9, 3.9), [48 次查表累加估距], fill: green-f, stroke-col: green-s)
  rbox(draw, (12.4, 0.45), (16.9, 1.8), [输出近似近邻 Top-$K$], fill: green-f, stroke-col: green-s)
  line((14.65, 4.6), (14.65, 3.9), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((14.65, 2.55), (14.65, 1.8), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 跨阶段连接线
  line((4.8, 5.15), (12.4, 5.15), stroke: (paint: blue-s, thickness: 0.85pt, dash: "dashed"), mark: arr(blue-s))
  line((4.8, 3.22), (6.3, 3.22), stroke: 0.9pt + green-s, mark: arr(green-s))
  line((10.9, 1.18), (12.4, 3.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))
})
