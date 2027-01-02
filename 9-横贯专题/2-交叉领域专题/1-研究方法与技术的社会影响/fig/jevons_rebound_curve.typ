// 算力扩张中的杰文斯悖论与弹性反弹曲线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：因果传递链
  rect((0, 0), (7.6, 7.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((3.8, 7.3), anchor: "center", text(fill: accent)[算力效率反弹因果链])

  boxnode(draw, (0.55, 5.55), (7.05, 6.75),
    small(text(fill: blue)[1. 跨层优化使单任务能效提升 $gamma$ 倍]),
    bg: blue_bg, c: blue)
  line((3.8, 5.55), (3.8, 4.95), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (0.55, 3.75), (7.05, 4.95),
    small(text(fill: accent)[2. 单位推理边际成本降至 $1 / gamma$]),
    bg: white, c: accent)
  line((3.8, 3.75), (3.8, 3.15), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (0.55, 1.95), (7.05, 3.15),
    small(text(fill: orange)[3. 激发高弹性新场景，需求增至 $gamma^epsilon$ 倍]),
    bg: orange_bg, c: orange)
  line((3.8, 1.95), (3.8, 1.35), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (0.55, 0.3), (7.05, 1.35),
    small(text(fill: redc)[4. 稳态总能耗比 $E_"new" / E_"old" = gamma^(epsilon - 1)$]),
    bg: red_bg, c: redc)

  // 右面板：三条弹性演化曲线 (gamma in [1, 10])
  rect((8.0, 0), (17.6, 7.8), radius: 0.14, fill: white, stroke: 0.75pt + border)
  content((12.8, 7.3), anchor: "center", text(fill: ink)[稳态总能耗比随能效倍数 $gamma$ 演化])

  // 坐标原点 (9.4, 1.35), x: gamma 1..10 -> 9.4..15.7 (scale 0.70/unit), 留右侧放终值标注
  // y: ratio 0..2.5 -> 1.35..6.35 (scale 2.00/unit)
  line((9.4, 1.35), (16.2, 1.35), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.4, 1.35), (9.4, 6.75), stroke: 0.85pt + ink, mark: arrow(ink))
  content((12.8, 0.45), anchor: "center", small[单任务能效提升倍数 $gamma$])
  content((8.7, 4.05), anchor: "center", tiny[总能耗\ 比值])

  for (g, x) in ((1, 9.4), (4, 11.5), (7, 13.6), (10, 15.7)) {
    line((x, 1.25), (x, 1.35), stroke: 0.7pt + slate)
    content((x, 0.98), anchor: "center", tiny(text(fill: slate)[#g]))
  }
  for (r, y) in ((0.0, 1.35), (1.0, 3.35), (2.0, 5.35)) {
    line((9.3, y), (9.4, y), stroke: 0.7pt + slate)
    content((9.18, y), anchor: "east", tiny(text(fill: slate)[#r]))
  }

  // y = 1.0 盈亏基准线
  line((9.4, 3.35), (15.7, 3.35), stroke: (paint: slate, thickness: 0.75pt, dash: "dashed"))
  content((15.85, 3.35), anchor: "west", tiny(text(fill: slate)[$1.0 times$]))

  // 红色曲线: epsilon = 1.35
  line((9.4, 3.35), (10.1, 3.90), (11.5, 4.60), (13.6, 5.30), (15.7, 5.83), stroke: 1.35pt + redc)
  circle((15.7, 5.83), radius: 0.08, fill: redc, stroke: none)
  content((15.88, 5.83), anchor: "west", tiny(text(fill: redc)[$2.24 times$]))

  // 蓝色曲线: epsilon = 0.50
  line((9.4, 3.35), (10.1, 2.76), (11.5, 2.35), (13.6, 2.11), (15.7, 1.98), stroke: 1.25pt + blue)
  circle((15.7, 1.98), radius: 0.08, fill: blue, stroke: none)
  content((15.88, 2.15), anchor: "west", tiny(text(fill: blue)[$0.32 times$]))

  // 绿色曲线: epsilon = 0.0
  line((9.4, 3.35), (10.1, 2.35), (11.5, 1.85), (13.6, 1.64), (15.7, 1.55), stroke: 1.25pt + green)
  circle((15.7, 1.55), radius: 0.08, fill: green, stroke: none)
  content((15.88, 1.55), anchor: "west", tiny(text(fill: green)[$0.10 times$]))

  // 左上紧凑图例（位于红线上方空白区）
  rect((9.65, 5.42), (13.35, 6.82), radius: 0.1, fill: slate_bg, stroke: 0.6pt + border)
  line((9.82, 6.52), (10.22, 6.52), stroke: 1.35pt + redc)
  content((10.35, 6.52), anchor: "west", tiny(text(fill: redc)[$epsilon = 1.35$ 回火]))
  line((9.82, 6.12), (10.22, 6.12), stroke: 1.25pt + blue)
  content((10.35, 6.12), anchor: "west", tiny(text(fill: blue)[$epsilon = 0.50$ 部分反弹]))
  line((9.82, 5.72), (10.22, 5.72), stroke: 1.25pt + green)
  content((10.35, 5.72), anchor: "west", tiny(text(fill: green)[$epsilon = 0.00$ 静态节能]))
})
