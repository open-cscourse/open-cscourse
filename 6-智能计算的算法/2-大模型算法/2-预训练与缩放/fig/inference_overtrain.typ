#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 4.95), (17.70, 6.00),
    [固定目标损失 $L = 1.974$ 与累计服务 200T 词元的全周期总算力 $C_("total") = 6 N D_("train") + 2 N D_("infer")$],
    bg: slt_f, st: slt_s)

  // 方案一：训练算力最优点 72B
  card(draw, (0.0, 2.85), (5.80, 4.35),
    [训练算力最优点（72B）\ 训练 1.33T 词元（词参比 18.5）],
    bg: white, st: slt_s)

  rect((6.20, 3.15), (6.45, 4.05), fill: blue_f, stroke: 0.85pt + blue_s)
  content((6.75, 4.42), anchor: "center", sm(text(fill: blue_s)[训练 0.58]))
  card(draw, (6.45, 3.15), (17.65, 4.05),
    sm[在线推理算力 28.8（总计 $29.4 times 10^(24)$ FLOPs）],
    bg: org_f, st: org_s, rad: 0.06)

  // 方案二：推理感知过度训练点 18B
  card(draw, (0.0, 0.65), (5.80, 2.15),
    [推理感知过训练点（18B）\ 训练 24.1T 词元（词参比 1340）],
    bg: grn_f, st: grn_s)

  rect((6.20, 0.95), (7.22, 1.85), fill: blue_f, stroke: 0.85pt + blue_s)
  content((6.71, 0.52), anchor: "center", sm(text(fill: blue_s)[训练 2.60]))
  card(draw, (7.22, 0.95), (10.15, 1.85),
    sm[推理 7.20],
    bg: grn_f, st: grn_s, rad: 0.06)

  card(draw, (10.65, 0.65), (17.65, 2.15),
    [在线单步推理开销降低 75%\ 全生命周期总算力降低 67%],
    bg: blue_f, st: blue_s)
})
