// 参数移位求导法则与微小步长有限差分对比机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：一阶谐波曲线上的参数移位与有限差分
  rect((0, 0), (9.4, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.7, 7.08), anchor: "center", text(fill: blue)[单参数正余弦曲线：宏观移位与微小差分对比])

  rect((0.35, 0.35), (9.05, 6.68), radius: 0.1, fill: white, stroke: 0.7pt + border)

  // 坐标轴
  line((0.95, 1.25), (8.75, 1.25), stroke: 0.75pt + slate, mark: arrow(slate))
  line((1.15, 1.15), (1.15, 6.25), stroke: 0.75pt + slate, mark: arrow(slate))
  content((8.55, 0.92), anchor: "center", tiny($theta_k$))
  content((1.85, 6.18), anchor: "center", tiny($E(theta_k)$))

  // 正弦曲线 E(x) = 3.6 + 1.65 * sin((x - 1.7) * 0.95)
  let pts = ()
  for i in range(41) {
    let x = 1.3 + i * 0.18
    let y = 3.6 + 1.65 * calc.sin((x - 1.7) * 0.95)
    pts.push((x, y))
  }
  line(..pts, stroke: 1.1pt + blue)

  // 当前工作点 x0 = 4.65 -> (4.65 - 1.7)*0.95 = 2.8025 rad, sin=0.3326, cos=-0.9430
  // 换用斜率为正的清晰点 x0 = 2.35 -> (2.35-1.7)*0.95 = 0.6175, 但 pi/2 对应 dx = 1.5708/0.95 = 1.653
  // 选用周期缩放 k = 0.85, x0 = 4.6, pi/2 -> dx = 1.85, 左点 2.75, 右点 6.45
  // 让我们精确用 k = 0.95, x0 = 4.95 -> arg = 3.0875 (接近 pi, 斜率陡负); 选 x0 = 5.0 更好还是换相位?
  // 直接让点在曲线中心偏右: 改为上面已画曲线的精确点 x0 = 4.95, dx = 1.6535 -> xm = 3.2965, xp = 6.6035
  let x0 = 4.95
  let dx = 1.6535
  let xm = x0 - dx
  let xp = x0 + dx
  let y0 = 3.6 + 1.65 * calc.sin((x0 - 1.7) * 0.95)
  let ym = 3.6 + 1.65 * calc.sin((xm - 1.7) * 0.95)
  let yp = 3.6 + 1.65 * calc.sin((xp - 1.7) * 0.95)

  // 真实切线（蓝色虚线）
  let slope = 1.65 * 0.95 * calc.cos((x0 - 1.7) * 0.95)
  line((x0 - 0.9, y0 - 0.9 * slope), (x0 + 0.9, y0 + 0.9 * slope), stroke: (paint: blue, thickness: 0.85pt, dash: "dashed"))

  // 宏观参数移位割线（绿色实线，与切线严格平行！）
  line((xm, ym), (xp, yp), stroke: 1.0pt + green)
  line((xm, 1.25), (xm, ym), stroke: (paint: green, thickness: 0.65pt, dash: "dotted"))
  line((xp, 1.25), (xp, yp), stroke: (paint: green, thickness: 0.65pt, dash: "dotted"))
  circle((xm, ym), radius: 0.11, fill: green, stroke: green)
  circle((xp, yp), radius: 0.11, fill: green, stroke: green)
  circle((x0, y0), radius: 0.10, fill: blue, stroke: blue)

  // 微小有限差分两点 + 重叠散粒误差棒（红色）
  let fd = 0.24
  let xf1 = x0 - fd
  let xf2 = x0 + fd
  let yf1 = 3.6 + 1.65 * calc.sin((xf1 - 1.7) * 0.95)
  let yf2 = 3.6 + 1.65 * calc.sin((xf2 - 1.7) * 0.95)
  line((xf1, yf1 - 0.42), (xf1, yf1 + 0.42), stroke: 0.9pt + redc)
  line((xf2, yf2 - 0.42), (xf2, yf2 + 0.42), stroke: 0.9pt + redc)
  circle((xf1, yf1), radius: 0.08, fill: redc, stroke: redc)
  circle((xf2, yf2), radius: 0.08, fill: redc, stroke: redc)

  // 横轴标记与图内标注
  content((xm, 0.92), anchor: "center", tiny(text(fill: green)[$theta_k - pi/2$]))
  content((x0, 0.92), anchor: "center", tiny(text(fill: blue)[$theta_k$]))
  content((xp, 0.92), anchor: "center", tiny(text(fill: green)[$theta_k + pi/2$]))

  content((6.85, 5.55), anchor: "center", tiny(text(fill: redc)[有限差分 $plus.minus delta$\ 误差棒重叠失真]))
  content((2.65, 2.32), anchor: "center", tiny(text(fill: green)[参数移位 $plus.minus pi/2$\ 割线与切线严格平行]))

  // 右面板：三种求导方案工程对比
  rect((9.8, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.7, 7.08), anchor: "center", text(fill: accent)[三种梯度机制在 QPU 实机上的可行性])

  boxnode(draw, (10.15, 5.0), (17.25, 6.62),
    small(text(fill: redc)[经典反向传播（QPU 不可行）\ 观测中间层即坍缩，不可克隆禁缓存]),
    bg: red_bg, c: redc)

  boxnode(draw, (10.15, 2.95), (17.25, 4.65),
    small(text(fill: orange)[微小步长有限差分（易被噪声遮蔽）\ 真差 $O(delta)$ 除以 $2delta$，噪声放大 $1/(sqrt(2)delta)$]),
    bg: orange_bg, c: orange)

  boxnode(draw, (10.15, 0.35), (17.25, 2.6),
    small(text(fill: green)[参数移位法则（实机精确解析梯度）\ $partial_k E = 1/2 [E(theta_k + pi/2) - E(theta_k - pi/2)]$\ 误差不放大：标准差 $<= 1/sqrt(2 N_"shots")$\ 吞吐账单：每步 $P$ 参数需 $2 P N_"shots"$ 次]),
    bg: green_bg, c: green)
})
