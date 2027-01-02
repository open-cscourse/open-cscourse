// NISQ 退极化噪声酉门折叠与理查森零噪声外推机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：酉门折叠放大噪声
  rect((0, 0), (8.0, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.0, 7.08), anchor: "center", text(fill: blue)[酉门折叠：受控放大门级退极化噪声])

  // 1x 线路
  rect((0.35, 5.45), (7.65, 6.55), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((1.15, 6.0), anchor: "center", small(text(fill: blue)[$lambda = 1$]))
  line((1.85, 6.0), (5.55, 6.0), stroke: 0.8pt + ink)
  boxnode(draw, (2.35, 5.65), (3.15, 6.35), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  content((6.55, 6.0), anchor: "center", tiny(text(fill: slate)[原始噪声]))

  // 3x 折叠
  rect((0.35, 3.85), (7.65, 5.05), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((1.15, 4.45), anchor: "center", small(text(fill: orange)[$lambda = 3$]))
  line((1.85, 4.45), (5.55, 4.45), stroke: 0.8pt + ink)
  boxnode(draw, (2.1, 4.1), (2.8, 4.8), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  boxnode(draw, (3.05, 4.1), (3.8, 4.8), tiny(text(fill: orange)[$U^dagger$]), bg: orange_bg, c: orange)
  boxnode(draw, (4.05, 4.1), (4.75, 4.8), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  content((6.55, 4.45), anchor: "center", tiny(text(fill: orange)[3 倍门噪]))

  // 5x 折叠
  rect((0.35, 2.25), (7.65, 3.45), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((1.15, 2.85), anchor: "center", small(text(fill: redc)[$lambda = 5$]))
  line((1.85, 2.85), (5.65, 2.85), stroke: 0.8pt + ink)
  boxnode(draw, (1.92, 2.52), (2.52, 3.18), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  boxnode(draw, (2.66, 2.52), (3.32, 3.18), tiny(text(fill: orange)[$U^dagger$]), bg: orange_bg, c: orange)
  boxnode(draw, (3.46, 2.52), (4.06, 3.18), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  boxnode(draw, (4.2, 2.52), (4.86, 3.18), tiny(text(fill: orange)[$U^dagger$]), bg: orange_bg, c: orange)
  boxnode(draw, (5.0, 2.52), (5.6, 3.18), tiny(text(fill: blue)[$U$]), bg: blue_bg, c: blue)
  content((6.65, 2.85), anchor: "center", tiny(text(fill: redc)[5 倍门噪]))

  boxnode(draw, (0.35, 0.35), (7.65, 1.88),
    small(text(fill: ink)[理想酉恒等 $U (U^dagger U)^m = U$，免额外物理比特\ 退极化信道使布洛赫矢量按 $(1-p)^lambda$ 收缩]),
    bg: blue_bg, c: blue)

  // 右面板：理查森外推曲线与方差代价
  rect((8.45, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.02, 7.08), anchor: "center", text(fill: accent)[理查森零噪声外推（ZNE）与方差放大代价])

  rect((8.8, 2.25), (17.25, 6.68), radius: 0.1, fill: white, stroke: 0.7pt + border)

  // 坐标轴
  line((9.75, 2.75), (16.85, 2.75), stroke: 0.75pt + slate, mark: arrow(slate))
  line((9.75, 2.75), (9.75, 6.38), stroke: 0.75pt + slate, mark: arrow(slate))
  content((16.15, 2.46), anchor: "center", tiny[噪声倍数 $lambda$])
  content((10.65, 6.32), anchor: "center", tiny[$chevron.l Z chevron.r$])

  // 外推虚线 (lambda=0 -> 1) 与实测拟合实线 (lambda=1 -> 3 -> 5)
  line((9.75, 5.75), (11.15, 5.02), stroke: (paint: green, thickness: 1.1pt, dash: "dashed"))
  line((11.15, 5.02), (13.75, 3.92), (16.35, 3.18), stroke: 1.1pt + blue)

  // 实测点与误差棒 (lambda = 1, 3, 5)
  for pair in ((11.15, 5.02), (13.75, 3.92), (16.35, 3.18)) {
    let px = pair.at(0)
    let py = pair.at(1)
    line((px, py - 0.18), (px, py + 0.18), stroke: 0.85pt + blue)
    circle((px, py), radius: 0.1, fill: blue, stroke: blue)
  }

  // 外推点 (lambda = 0) 及放大的方差误差棒
  line((9.75, 5.75 - 0.45), (9.75, 5.75 + 0.45), stroke: 1.1pt + orange)
  circle((9.75, 5.75), radius: 0.12, fill: green, stroke: green)

  content((11.65, 5.88), anchor: "center", tiny(text(fill: green)[ZNE 外推 0.852]))
  content((12.35, 5.25), anchor: "center", tiny(text(fill: blue)[1x 含噪 0.786]))
  content((15.0, 4.65), anchor: "center", tiny(text(fill: orange)[外推点方差放大 5.22x]))

  content((9.75, 2.46), anchor: "center", tiny[0])
  content((11.15, 2.46), anchor: "center", tiny[1])
  content((13.75, 2.46), anchor: "center", tiny[3])
  content((16.35, 2.46), anchor: "center", tiny[5])

  boxnode(draw, (8.8, 0.35), (17.25, 1.88),
    small(text(fill: orange)[偏差由 0.066 压低 70 倍至 0.0009，代价是方差放大\ 总采样预算增 10 至 15 倍，仅适用于浅层 NISQ 线路]),
    bg: orange_bg, c: orange)
})
