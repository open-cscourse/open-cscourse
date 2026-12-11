// 左：模拟存内计算的交叉阵列。右：它仍然落在一条 Roofline 上。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.0, 5.1), strong(small[把乘加做进存储阵列]))
  let n = 4
  let x0 = 1.5
  let y0 = 1.9
  let dx = 0.78
  let dy = 0.68
  for r in range(n) {
    line((0.9, y0 + r * dy), (x0 + (n - 1) * dx + 0.3, y0 + r * dy), stroke: 0.7pt + ink)
  }
  for c in range(n) {
    line((x0 + c * dx, y0 + (n - 1) * dy + 0.3), (x0 + c * dx, 1.25), stroke: 0.7pt + ink)
  }
  for r in range(n) {
    for c in range(n) {
      circle((x0 + c * dx, y0 + r * dy), radius: 0.15, fill: accent.lighten(65%),
        stroke: 0.5pt + accent)
    }
  }
  content((x0 + 1.5 * dx, y0 + (n - 1) * dy + 0.55), anchor: "south",
    text(size: 5.5pt)[每个交叉点存一个电导])
  rect((0.0, y0 - 0.34), (0.9, y0 + (n - 1) * dy + 0.34), radius: 0.08,
    fill: luma(235), stroke: 0.7pt + ink)
  content((0.45, y0 + 1.5 * dy), text(size: 5.5pt)[数模\ 转换])
  for r in range(n) { content((1.18, y0 + r * dy + 0.17), text(size: 5pt)[$V_#r$]) }
  rect((x0 - 0.45, 0.75), (x0 + (n - 1) * dx + 0.45, 1.25), radius: 0.08,
    fill: luma(235), stroke: 0.7pt + ink)
  content((x0 + 1.5 * dx, 1.0), text(size: 5.5pt)[模数转换])
  content((x0 + 1.5 * dx, 0.6), anchor: "north", text(size: 6pt)[$I_j = sum_i G_(i j) V_i$])
  // 右：Roofline 照旧成立
  let bx = 5.6
  content((bx + 2.4, 5.1), strong(small[Roofline 照旧成立]))
  line((bx + 0.6, 0.9), (bx + 4.8, 0.9), stroke: 0.7pt + ink, mark: arrow(ink))
  line((bx + 0.6, 0.9), (bx + 0.6, 4.4), stroke: 0.7pt + ink, mark: arrow(ink))
  content((bx + 4.8, 0.75), anchor: "north-east", text(size: 5.5pt)[算术强度])
  content((bx + 0.5, 4.4), anchor: "south-west", text(size: 5.5pt)[性能])
  line((bx + 0.6, 0.9), (bx + 2.4, 3.5), stroke: 1.2pt + accent)
  line((bx + 2.4, 3.5), (bx + 4.7, 3.5), stroke: 1.2pt + accent)
  content((bx + 1.4, 1.35), anchor: "west", text(size: 5.5pt)[斜线由外面那套数字\ 系统的带宽决定])
  content((bx + 3.5, 3.65), anchor: "south", text(size: 5.5pt)[水平段由一次矩阵向量乘的\ 延迟与阵列利用率决定])
  circle((bx + 1.5, 2.2), radius: 0.09, fill: warn, stroke: none)
  content((bx + 1.8, 2.05), anchor: "west", text(size: 5.5pt, fill: warn.darken(10%))[端到端跑一个网络\ 仍然落在斜线上])
})
