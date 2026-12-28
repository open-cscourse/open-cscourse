// 量化感知训练中伪量化节点插入拓扑与反向传播直通估计器导数传递机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.14

  // 左面板：伪量化前反向计算图（含批归一化折叠与可学习步长 LSQ）
  rect((0, 0.58), (6.90, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((3.45, 5.42), anchor: "center", [*量化感知训练（QAT）中的伪量化前反向通路*])

  unit(draw, (0.28, 4.10), (2.58, 4.96),
    tiny[*全精度主权重 $W$*\ （已折叠批归一化）], bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.28, 2.86), (2.58, 3.68),
    tiny[*可学习步长 $s$*\ （LSQ 联合更新）], bg: accent.lighten(88%), c: accent, w: 0.75pt)

  unit(draw, (3.18, 3.38), (5.05, 4.66),
    tiny[*伪量化节点*\ 先离散取整\ 再反量化为\ 浮点 $hat(W)$], new: true, w: 0.85pt)

  unit(draw, (0.28, 1.48), (2.58, 2.34),
    tiny[*前层激活 $X$*\ 经激活伪量化得 $hat(X)$], bg: white, c: ink, w: 0.75pt)

  unit(draw, (3.18, 1.48), (6.65, 2.34),
    tiny[*浮点矩阵乘或卷积算子*\ 输出 $Y = hat(X) hat(W)^top$ 模拟量化噪声], bg: white, c: accent, w: 0.8pt)

  // 前向实线箭头（深色/青色）
  line((2.58, 4.46), (3.15, 4.24), stroke: 0.85pt + ink, mark: arrow(ink))
  line((2.58, 3.32), (3.15, 3.74), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.05, 4.02), (5.65, 4.02), stroke: 0.85pt + ink)
  line((5.65, 4.02), (5.65, 2.37), stroke: 0.85pt + ink, mark: arrow(ink))
  content((6.16, 3.32), anchor: "center", tiny[前向\ $hat(W)$])
  line((2.58, 1.91), (3.15, 1.91), stroke: 0.85pt + ink, mark: arrow(ink))

  // 反向梯度虚线箭头（红色 STE 绕过不可导取整）
  line((4.95, 2.37), (4.95, 3.35), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  line((3.15, 4.52), (2.61, 4.72), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  line((3.15, 3.52), (2.61, 3.12), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((4.12, 2.86), anchor: "center", tiny(text(fill: warn)[反向梯度回传]))

  content((3.45, 0.98), anchor: "center",
    tiny[权重更新作用于高精度副本 $W$，防微梯度被抹平])

  // 右面板：前向阶梯曲线与反向 STE 矩形导数窗口
  let dx = 7.24
  rect((dx, 0.58), (W, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.45, 5.42), anchor: "center", text(fill: accent)[*前向伪量化阶梯与反向直通估计器（STE）*])

  // 上框：前向阶梯函数 hat(x)
  rect((dx + 0.24, 3.24), (W - 0.24, 5.06), radius: 0.10, stroke: 0.75pt + accent, fill: white)
  let cx = dx + 3.45
  let cy = 4.12
  line((dx + 0.75, cy), (W - 0.65, cy), stroke: 0.7pt + grey.darken(25%), mark: arrow(ink))
  line((cx, 3.38), (cx, 4.94), stroke: 0.7pt + grey.darken(25%), mark: arrow(ink))
  // 恒等参考斜线 y = x
  line((cx - 1.55, cy - 0.66), (cx + 1.55, cy + 0.66), stroke: (paint: grey.darken(30%), thickness: 0.7pt, dash: "dashed"))
  // 阶梯线（5 阶：-2, -1, 0, +1, +2，每阶宽 0.62，高 0.26）
  // 左饱和
  line((cx - 2.35, cy - 0.52), (cx - 1.55, cy - 0.52), stroke: 1.15pt + accent)
  for k in (-2, -1, 0, 1, 2) {
    let x_l = cx + (k - 0.5) * 0.62
    let x_r = cx + (k + 0.5) * 0.62
    let y_v = cy + k * 0.26
    line((x_l, y_v), (x_r, y_v), stroke: 1.15pt + accent)
    if k < 2 {
      line((x_r, y_v), (x_r, y_v + 0.26), stroke: 0.85pt + accent)
    }
  }
  // 右饱和
  line((cx + 1.55, cy + 0.52), (cx + 2.35, cy + 0.52), stroke: 1.15pt + accent)
  content((dx + 1.68, 4.62), anchor: "center", tiny[*前向输出 $hat(x)$*\ 真实导数处处为 $0$])
  content((cx - 1.55, 3.44), anchor: "center", tiny[$x_min$])
  content((cx + 1.55, 3.44), anchor: "center", tiny[$x_max$])

  // 下框：反向 STE 导数窗口
  rect((dx + 0.24, 0.82), (W - 0.24, 2.98), radius: 0.10, stroke: 0.75pt + warn, fill: white)
  let by = 1.66
  line((dx + 0.75, by), (W - 0.65, by), stroke: 0.75pt + ink, mark: arrow(ink))
  line((cx, 1.42), (cx, 2.82), stroke: 0.75pt + ink, mark: arrow(ink))
  // 矩形导数门限：[-1.55, +1.55] 内为 1 (y = by + 0.80)，外部为 0 (y = by)
  rect((cx - 1.55, by), (cx + 1.55, by + 0.80), fill: warn.lighten(88%), stroke: none)
  line((cx - 2.40, by), (cx - 1.55, by), stroke: 1.25pt + warn)
  line((cx - 1.55, by), (cx - 1.55, by + 0.80), stroke: 1.1pt + warn)
  line((cx - 1.55, by + 0.80), (cx + 1.55, by + 0.80), stroke: 1.25pt + warn)
  line((cx + 1.55, by + 0.80), (cx + 1.55, by), stroke: 1.1pt + warn)
  line((cx + 1.55, by), (cx + 2.40, by), stroke: 1.25pt + warn)

  content((cx + 0.18, by + 0.94), anchor: "west", tiny(text(fill: warn)[*近似导数 $= 1$*]))
  content((cx - 2.04, by + 0.20), anchor: "center", tiny[饱和 $0$])
  content((cx + 2.04, by + 0.20), anchor: "center", tiny[饱和 $0$])
  content((cx - 1.55, by - 0.05), anchor: "north", tiny[$x_min$])
  content((cx + 1.55, by - 0.05), anchor: "north", tiny[$x_max$])
  content((dx + 3.45, 1.02), anchor: "center", tiny[$partial hat(x) \/ partial x approx II(x_min <= x <= x_max)$ 在合法区间内直通传梯度])

  content((W / 2, 0.20), anchor: "center",
    small[伪量化在前向注入取整噪声，直通估计器在反向用门限恒等导数打通离散算子的梯度优化闭环])
})
