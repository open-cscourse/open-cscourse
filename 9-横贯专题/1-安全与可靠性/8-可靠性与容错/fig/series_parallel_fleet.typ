// 图2：串联集群故障放大、并联冗余边界与 MTTR 高可用杠杆
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左上：串联同步集群
  rect((0, 4.3), (8.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((4.3, 7.75), anchor: "center", text(fill: redc)[串联同步集群（任一节点失效即中断）])

  boxnode(draw, (0.4, 6.0), (2.2, 7.1), tiny[GPU 1], bg: white, c: slate)
  line((2.2, 6.55), (2.8, 6.55), stroke: 0.8pt + slate, mark: arrow(slate))
  boxnode(draw, (2.8, 6.0), (4.6, 7.1), tiny[GPU 2], bg: white, c: slate)
  line((4.6, 6.55), (5.5, 6.55), stroke: (paint: slate, thickness: 0.8pt, dash: "dotted"))
  content((5.05, 6.8), anchor: "center", tiny[$dots.c$])
  boxnode(draw, (5.6, 6.0), (8.2, 7.1), tiny(text(fill: redc)[GPU $N$ 掉卡]), bg: red_bg, c: redc)

  content((4.3, 5.15), anchor: "center", small[$lambda_"cluster" = N lambda, quad "MTTF"_"cluster" = "MTTF" / N$])
  content((4.3, 4.62), anchor: "center", tiny(text(fill: redc)[例：单卡 5 万小时，$N = 10^4$ 卡集群骤降至 5 小时]))

  // 右上：独立并联冗余与共模陷阱
  rect((9.2, 4.3), (17.8, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((13.5, 7.75), anchor: "center", text(fill: green)[并联冗余（跨故障域消除共模单点）])

  boxnode(draw, (10.2, 6.45), (14.0, 7.3), tiny(text(fill: green)[实例 1（可用区 A）]), bg: green_bg, c: green)
  boxnode(draw, (10.2, 5.35), (14.0, 6.2), tiny(text(fill: green)[实例 2（可用区 B）]), bg: green_bg, c: green)
  line((9.5, 6.32), (10.2, 6.85), stroke: 0.8pt + green, mark: arrow(green))
  line((9.5, 6.32), (10.2, 5.78), stroke: 0.8pt + green, mark: arrow(green))
  line((14.0, 6.85), (14.8, 6.32), stroke: 0.8pt + green, mark: arrow(green))
  line((14.0, 5.78), (14.8, 6.32), stroke: 0.8pt + green, mark: arrow(green))
  boxnode(draw, (14.8, 5.75), (17.4, 6.9), tiny[自动路由\ 热备接管], bg: blue_bg, c: blue)

  content((13.5, 4.92), anchor: "center", small[$A_"parallel" = 1 - (1 - A)^k$])
  content((13.5, 4.52), anchor: "center", tiny(text(fill: orange)[共享电源或同源缺陷将击穿独立假设]))

  // 下半部：MTTR 缩短十倍 vs MTTF 翻倍的停机预算对比
  rect((0, 0.0), (17.8, 3.85), radius: 0.14, fill: white, stroke: 0.75pt + accent)
  content((8.9, 3.45), anchor: "center", text(fill: accent)[高可用杠杆对比（单机基线 MTTF $= 50{,}000$ 小时）])

  // 条形图
  content((3.1, 2.65), anchor: "east", small[基线（人工 5 h）])
  rect((3.3, 2.38), (13.8, 2.92), radius: 0.08, fill: orange_bg, stroke: 0.75pt + orange)
  content((14.1, 2.65), anchor: "west", small(text(fill: orange)[52.55 分/年（99.99%）]))

  content((3.1, 1.75), anchor: "east", small[寿命翻倍（10 万 h）])
  rect((3.3, 1.48), (8.55, 2.02), radius: 0.08, fill: blue_bg, stroke: 0.75pt + blue)
  content((8.85, 1.75), anchor: "west", small(text(fill: blue)[26.28 分/年（99.995%）]))

  content((3.1, 0.85), anchor: "east", small[自动恢复（0.5 h）])
  rect((3.3, 0.58), (4.35, 1.12), radius: 0.08, fill: green_bg, stroke: 0.75pt + green)
  content((4.65, 0.85), anchor: "west", small(text(fill: green)[5.26 分/年（99.999%，达成五个九）]))
})
