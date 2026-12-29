// 逐张量、逐词元配合逐通道、以及逐分组三级量化粒度的缩放网格与内积外提边界。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let cw = 5.40
  let gap = 0.50
  let cs = 0.56
  let gy = 2.40

  // 面板 1：逐张量粒度
  let x0 = 0.0
  rect((x0, 0), (x0 + cw, 5.80), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((x0 + cw / 2, 5.34), anchor: "center", small[*逐张量粒度*])
  let gx0 = x0 + 0.72
  for r in range(4) {
    for c in range(4) {
      rect((gx0 + c * cs, gy + r * cs), (gx0 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: white, stroke: 0.65pt + slt_s)
    }
  }
  unit(draw, (x0 + 3.35, gy + 0.52), (x0 + 5.02, gy + 1.72),
    tiny[单一标量 \ 步长 $s$], bg: org_bg, c: org_s, w: 0.75pt)
  line((gx0 + 4 * cs + 0.08, gy + 2 * cs), (x0 + 3.30, gy + 2 * cs), stroke: 0.8pt + org_s, mark: arrow(org_s))
  unit(draw, (x0 + 0.30, 0.30), (x0 + cw - 0.30, 1.85),
    tiny[整张矩阵共享单一步长 \ 大幅值通道拖累全局精度], bg: white, c: slt_s, w: 0.75pt)

  // 面板 2：激活逐词元 + 权重逐输出通道
  let x1 = cw + gap
  rect((x1, 0), (x1 + cw, 5.80), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((x1 + cw / 2, 5.34), anchor: "center", small(text(fill: blue_s)[*逐词元配逐输出通道*]))
  let gx1 = x1 + 0.66
  let rcols = (blue_bg, blue_bg.darken(8%), grn_bg, blue_bg.darken(16%))
  for r in range(4) {
    for c in range(4) {
      rect((gx1 + c * cs, gy + r * cs), (gx1 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: rcols.at(r), stroke: 0.65pt + blue_s)
    }
    unit(draw, (gx1 + 4 * cs + 0.32, gy + r * cs + 0.04), (x1 + cw - 0.42, gy + (r + 1) * cs - 0.04),
      tiny[$s_(#(4 - r))^W$], bg: rcols.at(r), c: blue_s, w: 0.65pt)
  }
  unit(draw, (x1 + 0.30, 0.30), (x1 + cw - 0.30, 1.85),
    tiny[$s_i^X s_j^W sum_(k=1)^K q_(i,k)^X q_(j,k)^W$ \ 步长外提，原生整数核归约], bg: white, c: blue_s, w: 0.8pt)

  // 面板 3：逐分组粒度
  let x2 = 2 * (cw + gap)
  rect((x2, 0), (x2 + cw, 5.80), radius: 0.14, fill: slt_bg, stroke: 0.85pt + grn_s)
  content((x2 + cw / 2, 5.34), anchor: "center", small(text(fill: grn_s)[*沿归约维逐分组粒度*]))
  let gx2 = x2 + 0.56
  for r in range(4) {
    for c in range(4) {
      let fc = if calc.rem(r + calc.quo(c, 2), 2) == 0 { grn_bg } else { org_bg }
      rect((gx2 + c * cs, gy + r * cs), (gx2 + (c + 1) * cs, gy + (r + 1) * cs),
        fill: fc, stroke: 0.65pt + slt_s)
    }
  }
  line((gx2 + 2 * cs, gy - 0.08), (gx2 + 2 * cs, gy + 4 * cs + 0.08), stroke: 1.4pt + org_s)
  unit(draw, (gx2 + 4 * cs + 0.25, gy + 0.32), (x2 + cw - 0.32, gy + 1.92),
    tiny[子块步长 \ $s_(j, 1), s_(j, 2)$], bg: grn_bg, c: grn_s, w: 0.75pt)
  unit(draw, (x2 + 0.30, 0.30), (x2 + cw - 0.30, 1.85),
    tiny[归约维每 $g$ 列独立定标 \ 寄存器分段缩放兜底 4 位], bg: white, c: grn_s, w: 0.8pt)
})
