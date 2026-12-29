// 7.3.5 算子集收编与前反向联合计算图最小割重算划分
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半：算子集收编
  card(draw, (0.0, 2.85), (7.2, 4.45),
    [高层框架复合算子图\ #small[逾 2000 种算子（如 RMSNorm、SiLU）]],
    tone: "grey")

  line((3.6, 2.85), (3.6, 2.0), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  content((3.8, 2.42), anchor: "west", small(text(fill: c_blue)[递归数学拆解]))

  card(draw, (0.0, 0.2), (7.2, 2.0),
    [闭合核心原语集\ #small[约 250 个基础原语（Core ATen / StableHLO）]],
    tone: "blue")

  // 右半：AOTAutograd 前反向联合最小割
  card(draw, (8.6, 2.75), (17.2, 4.45),
    [高算力节点输出（矩阵乘与卷积）\ #small[重算代价极高，跨最小割写入显存保存]],
    tone: "blue")

  line((8.5, 2.32), (17.3, 2.32), stroke: (paint: c_orange, thickness: 1.0pt, dash: "dashed"))
  content((12.9, 2.52), anchor: "center", small(text(fill: c_orange)[最大流最小割边界（最小化显存流量）]))

  card(draw, (8.6, 0.2), (17.2, 1.9),
    [轻量逐元素激活（缩放、指数与门控）\ #small[省去显存落盘，并入反向融合核函数原地重算]],
    tone: "green")

  line((7.2, 1.1), (8.6, 3.4), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  line((7.2, 1.1), (8.6, 1.1), stroke: 0.85pt + c_green, mark: arrow(c_green))
})
