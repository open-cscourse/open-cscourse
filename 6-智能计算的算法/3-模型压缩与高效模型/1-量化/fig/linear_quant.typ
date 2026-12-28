// 对称线性量化与带零点非对称仿射量化映射对比及截断误差与舍入误差权衡图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.14

  // 左面板：对称与非对称仿射数轴映射
  rect((0, 0.58), (6.92, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(58%))
  content((3.46, 5.42), anchor: "center", [*对称线性量化与非对称仿射量化映射对比*])

  // 子框1：对称映射（偏态激活浪费负半轴码字）
  rect((0.24, 3.22), (6.68, 5.06), radius: 0.10, stroke: 0.75pt + ink.lighten(20%), fill: white)
  content((3.46, 4.80), anchor: "center", tiny[*对称量化（零点固定 $z = 0$，偏态激活 $[-0.8, 3.2]$）*])
  // 实数轴
  line((0.65, 4.30), (6.25, 4.30), stroke: 0.8pt + ink)
  // 负半轴浪费区间 [-3.2, -0.8]
  rect((0.85, 4.18), (2.53, 4.42), fill: warn.lighten(82%), stroke: 0.5pt + warn)
  // 有效区间 [-0.8, 3.2]
  rect((2.53, 4.18), (6.05, 4.42), fill: accent.lighten(82%), stroke: 0.6pt + accent)
  line((3.45, 4.10), (3.45, 4.50), stroke: 0.9pt + ink)
  content((3.45, 4.58), anchor: "south", tiny[$0$])
  content((0.85, 4.04), anchor: "north", tiny[$-3.2$])
  content((2.53, 4.04), anchor: "north", tiny[$-0.8$])
  content((6.05, 4.04), anchor: "north", tiny[$+3.2$])
  content((1.69, 4.30), anchor: "center", tiny(text(fill: warn)[空置码字]))
  content((3.46, 3.48), anchor: "center", tiny[区间扩至 $[-3.2, 3.2]$，近四成整数档位空置])

  // 子框2：非对称仿射映射（零点偏移 z 紧密贴合有效值域）
  rect((0.24, 0.82), (6.68, 2.98), radius: 0.10, stroke: 0.8pt + accent, fill: white)
  content((3.46, 2.72), anchor: "center", tiny(text(fill: accent)[*非对称仿射量化（$q = "clip"(floor(x / s + 0.5) + z)$）*]))
  // 实数轴 [-0.8, 3.2] -> 整数轴 [q_min, q_max]
  line((0.85, 2.18), (6.05, 2.18), stroke: 0.85pt + accent)
  rect((0.85, 2.07), (6.05, 2.29), fill: accent.lighten(84%), stroke: 0.6pt + accent)
  line((1.89, 2.00), (1.89, 2.36), stroke: 0.9pt + warn)
  content((1.89, 2.40), anchor: "south", tiny(text(fill: warn)[$x = 0$]))
  // 整数轴
  line((0.85, 1.48), (6.05, 1.48), stroke: 0.85pt + ink)
  for k in range(9) {
    let xk = 0.85 + k * (5.20 / 8)
    line((xk, 1.40), (xk, 1.56), stroke: 0.7pt + ink)
  }
  line((1.89, 1.98), (1.89, 1.60), stroke: 0.8pt + warn, mark: arrow(warn))
  content((0.85, 1.35), anchor: "north", tiny[$q_min$])
  content((1.89, 1.35), anchor: "north", tiny(text(fill: warn)[$z$（精确对零）]))
  content((6.05, 1.35), anchor: "north", tiny[$q_max$])
  content((3.46, 0.98), anchor: "center", tiny[码字贴合有效区间使步长 $s$ 缩窄，且 $0$ 精确映为 $z$])

  // 右面板：截断误差与舍入误差的 U 型权衡
  let dx = 7.28
  rect((dx, 0.58), (W, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.46, 5.42), anchor: "center", text(fill: accent)[*动态范围截断误差与阶梯舍入误差权衡*])

  rect((dx + 0.24, 1.76), (W - 0.24, 5.06), radius: 0.10, stroke: 0.75pt + accent, fill: white)
  // 坐标系原点 (ox, oy)
  let ox = dx + 0.95
  let oy = 2.44
  let aw = 5.35
  let ah = 2.28
  line((ox, oy), (ox + aw, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ah), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + aw / 2, oy - 0.48), anchor: "center", tiny[截断阈值 $alpha$（量化覆盖区间 $[-alpha, +alpha]$）])
  content((ox - 0.15, oy + ah - 0.15), anchor: "east", tiny[重构\ 误差])

  // 截断误差曲线（随 alpha 增大急剧下降，点划线或橙红色）
  bezier((ox + 0.35, oy + 2.05), (ox + 2.35, oy + 0.32), (ox + 0.95, oy + 0.95), (ox + 1.65, oy + 0.45),
    stroke: (paint: gold, thickness: 0.95pt, dash: "dashed"))
  bezier((ox + 2.35, oy + 0.32), (ox + 4.95, oy + 0.06), (ox + 3.15, oy + 0.16), (ox + 4.10, oy + 0.08),
    stroke: (paint: gold, thickness: 0.95pt, dash: "dashed"))
  content((ox + 1.28, oy + 1.82), anchor: "west", tiny(text(fill: gold)[截断误差]))

  // 舍入误差曲线（s^2 / 12 随 alpha 增大单调上升，青色虚线）
  bezier((ox + 0.35, oy + 0.10), (ox + 4.95, oy + 1.82), (ox + 2.15, oy + 0.32), (ox + 3.75, oy + 1.05),
    stroke: (paint: accent, thickness: 0.95pt, dash: "densely-dotted"))
  content((ox + 3.05, oy + 0.52), anchor: "west", tiny(text(fill: accent)[舍入误差 $s^2 / 12$]))

  // 总重构误差 U 型实线（谷底在 alpha* = ox + 2.35）
  bezier((ox + 0.35, oy + 2.15), (ox + 2.35, oy + 0.64), (ox + 1.00, oy + 1.15), (ox + 1.75, oy + 0.66),
    stroke: 1.25pt + warn)
  bezier((ox + 2.35, oy + 0.64), (ox + 4.95, oy + 1.88), (ox + 3.05, oy + 0.66), (ox + 3.95, oy + 1.18),
    stroke: 1.25pt + warn)
  content((ox + 3.65, oy + 1.75), anchor: "east", tiny(text(fill: warn)[*总均方误差*]))

  // 最优校准点 alpha*
  let ax = ox + 2.35
  line((ax, oy), (ax, oy + 0.64), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  circle((ax, oy + 0.64), radius: 0.08, fill: warn, stroke: none)
  content((ax, oy - 0.04), anchor: "north", tiny(text(fill: warn)[*$alpha^*$*]))

  unit(draw, (dx + 0.24, 0.78), (W - 0.24, 1.64),
    tiny[阈值过小引发饱和截断，阈值过大拉宽步长 $s$ 放大舍入\ 离线激活校准旨在定位总重构均方误差谷底 $alpha^*$],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.20), anchor: "center",
    small[线性量化以步长 $s$ 与零点 $z$ 衔接实数与整数，范围校准核心在于平衡尾部截断与阶梯舍入])
})
