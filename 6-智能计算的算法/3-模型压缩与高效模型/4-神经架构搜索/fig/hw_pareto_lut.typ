// 6.3.4 逐层算子硬件延迟查找表（LUT）与精度—延迟双目标帕累托最优前沿。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半部：逐层算子延迟查找表 (0 .. 6.55)
  rect((0.0, 0.15), (6.55, 5.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((3.27, 5.12), anchor: "center", small(text(fill: accent)[*逐层算子延迟查找表（LUT）预测*]))

  // 表头与三层示意行
  unit(draw, (0.28, 3.85), (6.27, 4.72),
    align(center)[#tiny[*第 $1$ 层候选*（输入 $112 times 112 times 32$）\
      `MBConv k3 e3` *1.8 ms* | `Fused k3 e3` *1.1 ms*]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.28, 2.75), (6.27, 3.62),
    align(center)[#tiny[*第 $2$ 层候选*（输入 $56 times 56 times 64$）\
      `MBConv k3 e6` *1.5 ms* | `MBConv k5 e6` *2.4 ms*]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.28, 1.65), (6.27, 2.52),
    align(center)[#tiny[*第 $L$ 层候选*（输入 $14 times 14 times 160$）\
      `MBConv k5 e6` *1.9 ms* | `Skip` 跳连 *0.1 ms*]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.28, 0.35), (6.27, 1.40),
    align(center)[#tiny[离线实测 $L times |cal(O)|$ 项单层耗时（数分钟完成）\
      微秒级累加 $hat("Lat")(a) = sum_l "LUT"(l, o_l)$]],
    bg: ok_col.lighten(90%), c: ok_col, w: 0.75pt)

  // 中间指向右半部的箭头
  line((6.60, 2.80), (7.22, 2.80), stroke: 0.85pt + ink, mark: arrow(ink))
  content((6.91, 3.22), anchor: "center", tiny[驱动\ 寻优])

  // 右半部：精度与延迟帕累托前沿坐标系 (7.30 .. 14.20)
  rect((7.30, 0.15), (14.20, 5.45), radius: 0.12, fill: white, stroke: 0.85pt + ink)
  content((10.75, 5.12), anchor: "center", small[*精度与真机延迟帕累托最优前沿*])

  // 坐标轴
  let ox = 8.15
  let oy = 0.95
  line((ox, oy), (13.85, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 4.70), stroke: 0.85pt + ink, mark: arrow(ink))
  content((11.05, 0.48), anchor: "center", tiny[目标设备实测推理延迟 $"Lat"(a)$（越左越快）])
  content((7.72, 2.85), angle: 90deg, anchor: "center", tiny[验证集准确率 $"Acc"$])

  // 被支配的内部次优架构点（灰色）
  let dom_pts = ((9.35, 1.75), (10.10, 2.15), (10.85, 2.45), (11.55, 2.85), (12.60, 3.40), (13.15, 3.85))
  for pt in dom_pts {
    circle(pt, radius: 0.09, fill: grey.darken(25%), stroke: 0.6pt + ink.lighten(35%))
  }

  // 同 FLOPs 但访存碎片化导致高延迟的反例点（红色警示）
  let bad_pt = (12.45, 3.05)
  circle(bad_pt, radius: 0.11, fill: warn.lighten(60%), stroke: 0.85pt + warn)
  content((12.35, 2.15), anchor: "center",
    align(center, tiny(text(fill: warn)[同 FLOPs 多分支网\ 访存受限致延迟右移])))
  line((12.35, 2.52), (12.43, 2.91), stroke: 0.7pt + warn, mark: arrow(warn))

  // 帕累托最优前沿点与折线（青色高亮）
  let p_pts = ((8.65, 1.95), (9.25, 2.85), (10.15, 3.55), (11.40, 4.05), (13.05, 4.35))
  for i in range(4) {
    line(p_pts.at(i), p_pts.at(i + 1), stroke: 1.35pt + accent)
  }
  for pt in p_pts {
    circle(pt, radius: 0.11, fill: accent, stroke: 0.8pt + white)
  }

  // 同 FLOPs 硬件友好点对比连线
  line((12.31, 3.07), (10.30, 3.52), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))

  content((8.95, 1.48), anchor: "center", tiny(text(fill: accent)[极紧端侧档]))
  content((10.10, 3.98), anchor: "center", tiny(text(fill: accent)[移动端均衡档]))
  content((12.85, 4.62), anchor: "center", tiny(text(fill: accent)[高算力精度档]))
})
