// 自动调优器扫过的 72 个配置里，片外字节数与周期数的分布。同一个算子、同一台机器，
// 配置选得好坏差 5.8 倍。点的坐标由 ../code/tune.py 测得，按分块边长分成三组。
#import "common.typ": *
#show: base
#let X = 9.4        // 横轴长度，对应 3000 千字节
#let Y = 5.0        // 纵轴长度，对应 230 千周期
#let px(b) = X * b / 3000
#let py(c) = Y * c / 230
#canvas(length: 1cm, {
  import draw: *
  // 坐标轴
  line((0, 0), (0, Y + 0.3), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0, 0), (X + 0.3, 0), stroke: 0.8pt + ink, mark: arrow(ink))
  for b in (0, 500, 1000, 1500, 2000, 2500, 3000) {
    line((px(b), 0), (px(b), -0.1), stroke: 0.6pt + ink)
    content((px(b), -0.18), anchor: "north", text(size: 5.5pt)[#b])
  }
  for c in (0, 50, 100, 150, 200) {
    line((0, py(c)), (-0.1, py(c)), stroke: 0.6pt + ink)
    content((-0.16, py(c)), anchor: "east", text(size: 5.5pt)[#c])
  }
  content((X / 2, -0.55), anchor: "north", small[片外访存，千字节])
  content((-0.3, Y + 0.45), anchor: "west", small[周期，千拍])
  // 三组配置
  let groups = (
    (14, accent, ((378.9, 37.3), (378.9, 67.3), (399.4, 37.3), (510.0, 38.6), (579.6, 42.4),
      (579.6, 67.0), (600.1, 42.3), (661.5, 67.3), (772.1, 66.3), (862.2, 67.0))),
    (7, accent.lighten(45%), ((469.0, 51.0), (669.7, 53.3), (800.8, 89.0), (856.1, 59.2),
      (856.1, 89.7), (1001.5, 90.5), (1022.0, 71.0), (1056.8, 73.1), (1056.8, 94.5),
      (1353.7, 98.1))),
    (4, luma(170), ((610.3, 92.1), (811.0, 93.7), (1072.6, 153.1), (1273.3, 156.4),
      (2154.0, 145.3), (2164.7, 163.7), (2354.7, 167.2), (2365.4, 187.4), (2379.8, 168.8),
      (2842.1, 217.2))),
  )
  for (tp, col, pts) in groups {
    for (b, c) in pts { circle((px(b), py(c)), radius: 0.075, fill: col, stroke: 0.3pt + ink) }
  }
  // 图例
  for (i, (tp, col, _)) in groups.enumerate() {
    circle((px(120) + i * 1.9, py(222)), radius: 0.075, fill: col, stroke: 0.3pt + ink)
    content((px(120) + i * 1.9 + 0.16, py(222)), anchor: "west", text(size: 6pt)[分块边长 #tp])
  }
  // 最优与最差
  line((px(399.4) + 0.1, py(37.3) - 0.08), (px(700), py(18)), stroke: 0.5pt + accent)
  content((px(700) + 0.05, py(18)), anchor: "west", text(size: 6pt, fill: accent)[
    最优的 37332 拍，正是前两小节手工选的那一个映射])
  line((px(2842.1) - 0.1, py(217.2) - 0.08), (px(2700), py(190)), stroke: 0.5pt + warn)
  content((px(2700) - 0.05, py(190)), anchor: "east", text(size: 6pt, fill: warn)[最差的 217226 拍])
})
