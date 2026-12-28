// 6.1.3 病态曲率峡谷中朴素 SGD、动量法与自适应 Adam 的轨迹对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧等高线面板 (0..8.15, 0..5.75)
  rect((0, 0), (8.15, 5.75), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((4.08, 5.36), anchor: "center", small[*狭长病态峡谷 $f(x, y) = 0.5 x^2 + 50 y^2$（条件数 $kappa = 100$）*])

  let cx = 4.65
  let cy = 2.55

  // 同心狭长椭圆等高线（完全收纳于左框 0.55..7.90 内）
  for (rx, ry) in ((3.25, 1.72), (2.55, 1.32), (1.88, 0.95), (1.22, 0.60), (0.58, 0.28)) {
    circle((cx, cy), radius: (rx, ry), stroke: (paint: ink.lighten(55%), thickness: 0.6pt, dash: "dashed"), fill: none)
  }

  // 坐标轴参考线
  line((0.55, cy), (7.80, cy), stroke: 0.55pt + ink.lighten(40%), mark: arrow(ink.lighten(40%)))
  line((cx, 0.45), (cx, 4.70), stroke: 0.55pt + ink.lighten(40%), mark: arrow(ink.lighten(40%)))
  content((7.90, cy), anchor: "west", tiny[$x$])
  content((cx + 0.12, 4.68), anchor: "west", tiny[$y$])

  // 起点与极小点
  let sx = 1.62
  let sy = 3.68
  circle((sx, sy), radius: 0.08, fill: ink, stroke: none)
  content((sx - 0.16, sy + 0.24), anchor: "center", tiny[*起点* $(x_0, y_0)$])

  circle((cx, cy), radius: 0.09, fill: ok_col, stroke: none)
  content((cx + 0.14, cy - 0.25), anchor: "west", tiny(text(fill: ok_col)[*谷底* $(0, 0)$]))

  // 1. 朴素 SGD 锯齿震荡折线（陡方向跨谷弹跳，缓方向进展迟缓）
  let sgd_pts = (
    (1.62, 3.68), (1.82, 1.48), (2.01, 3.52), (2.20, 1.64),
    (2.38, 3.36), (2.55, 1.80), (2.71, 3.22), (2.86, 1.94),
    (3.01, 3.10), (3.15, 2.06)
  )
  line(..sgd_pts, stroke: 1.05pt + warn, mark: arrow(warn))
  content((2.35, 0.58), anchor: "center", tiny(text(fill: warn)[*朴素 SGD* 跨谷剧烈震荡]))

  // 2. 动量法 Momentum 阻尼加速曲线
  bezier((1.62, 3.68), (3.10, 2.12), (2.05, 1.95), (2.62, 2.02), stroke: 1.1pt + ink)
  bezier((3.10, 2.12), (4.54, 2.53), (3.58, 2.22), (4.05, 2.66), stroke: 1.1pt + ink, mark: arrow(ink))
  content((3.92, 1.72), anchor: "center", tiny[*动量法* 抵消横向并纵向加速])

  // 3. 自适应 Adam 重缩放平滑直达曲线
  bezier((1.62, 3.68), (4.55, 2.60), (2.55, 3.12), (3.65, 2.72), stroke: 1.2pt + accent, mark: arrow(accent))
  content((3.62, 3.68), anchor: "center", tiny(text(fill: accent)[*Adam* 逐轴均方根对齐曲率]))

  // 右侧机理卡片栏 (8.46..14.20, 留足上下边距)
  let rx0 = 8.46
  let rx1 = 14.20

  unit(draw, (rx0, 3.94), (rx1, 5.75),
    align(center)[#text(fill: warn)[*朴素 SGD 的条件数枷锁*] \ #v(2pt)
      #tiny[稳定收敛要求步长 $eta < 2 / lambda_max$ \ 陡轴 $y$ 被迫压低全局学习率 \ 缓轴 $x$ 每步仅缩减约 $1 - 2 / kappa$]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (rx0, 1.97), (rx1, 3.78),
    align(center)[*动量阻尼与 Nesterov 前瞻* \ #v(2pt)
      #tiny[$m_t = beta_1 m_(t - 1) + g_t$ 指数滑动平均 \ 正负交替梯度相消、同向梯度累加 \ Nesterov 先迈惯性步再求导抑制过冲]],
    bg: grey.lighten(35%), c: ink, w: 0.8pt)

  unit(draw, (rx0, 0.00), (rx1, 1.81),
    align(center)[#text(fill: accent)[*自适应二阶矩坐标重缩放*] \ #v(2pt)
      #tiny[$v_t = beta_2 v_(t - 1) + (1 - beta_2) g_t^2$ \ 更新步除以 $sqrt(hat(v)_t) + epsilon$ 抹平量级差 \ 陡轴自动缩步、缓轴自动放大步幅]],
    new: true, w: 0.85pt)
})
