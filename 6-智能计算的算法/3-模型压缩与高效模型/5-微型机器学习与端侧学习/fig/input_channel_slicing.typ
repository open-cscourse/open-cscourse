// 卷积权重按输出通道切分与按输入通道切分的激活缓存对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左：按输出通道（行）切分
  rect((0.0, 0.2), (8.3, 5.8), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((4.15, 5.35), [按输出通道切分权重行])

  // W_l 矩阵：上半行可训，下半行冻结
  rect((0.55, 3.55), (2.75, 4.35), fill: orange_f, stroke: 0.85pt + orange_s)
  content((1.65, 3.95), small[可训行])
  rect((0.55, 2.35), (2.75, 3.55), fill: white, stroke: 0.75pt + grey_s)
  content((1.65, 2.95), small[冻结行])
  content((1.65, 4.68), small[$W_l$ ($C_"out" times C_"in"$)])

  content((3.20, 3.45), [$=$])

  // g_y 子集 * 完整 x_l^T
  rect((3.65, 3.55), (4.45, 4.35), fill: blue_f, stroke: 0.8pt + blue_s)
  content((4.05, 3.95), small[$g_y$])

  content((4.80, 3.95), [$times$])

  rect((5.05, 3.40), (8.00, 4.50), fill: orange_f, stroke: 0.85pt + orange_s)
  content((6.52, 3.95), small[完整输入 $x_l^top$\ 全 $C_"in"$ 通道])

  card(draw, (0.4, 0.50), (7.9, 1.85), small[求可训行梯度仍需乘上完整输入向量\ 前向激活缓存体积分毫未减], bg: orange_f, c: orange_s)

  // 右：按输入通道（列）切分
  rect((8.9, 0.2), (17.5, 5.8), radius: 0.16, fill: grey_f, stroke: 0.85pt + green_s)
  content((13.2, 5.35), [按输入通道子集 $S$ 切分权重列])

  // W_l 矩阵：左列可训，右列冻结在 Flash
  rect((9.40, 2.35), (10.50, 4.35), fill: green_f, stroke: 0.85pt + green_s)
  content((9.95, 3.35), small[$W_(l,:,S)$])
  rect((10.50, 2.35), (12.15, 4.35), fill: white, stroke: 0.75pt + grey_s)
  content((11.32, 3.35), small[Flash\ 冻结列])
  content((10.78, 4.68), small[$|S| = r C_"in"$])

  content((12.60, 3.35), [$=$])

  rect((13.05, 2.35), (13.85, 4.35), fill: blue_f, stroke: 0.8pt + blue_s)
  content((13.45, 3.35), small[$g_(y_l)$])

  content((14.20, 3.35), [$times$])

  rect((14.55, 3.00), (17.05, 3.70), fill: green_f, stroke: 0.85pt + green_s)
  content((15.80, 3.35), small[切片 $x_(l,S)^top$])

  card(draw, (9.3, 0.50), (17.1, 1.85), small[$g_(W_(l,:,S)) = g_(y_l) x_(l,S)^top$ 仅依赖选中通道\ 激活缓存与可训副本同步缩至比例 $r$], bg: green_f, c: green_s)
})
