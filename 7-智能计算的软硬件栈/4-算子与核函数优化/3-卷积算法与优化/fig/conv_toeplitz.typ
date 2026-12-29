// 7.4.3 二维滑动互相关与双层分块托普利茨稀疏矩阵乘法的代数等价结构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左卡片：二维滑动感受野与权重共享
  rect((0, 0), (7.80, 5.60), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((3.90, 5.14), anchor: "center", small[*二维滑动互相关与空间权重共享*])

  // 3x3 输入特征图（带虚线零填充外框）
  rect((0.30, 1.55), (2.60, 3.85), stroke: (paint: slt_s, thickness: 0.7pt, dash: "dashed"), fill: white)
  rect((0.56, 1.81), (2.34, 3.59), stroke: 0.8pt + ink, fill: blue_bg)
  // 两个重叠 2x2 滑动窗口
  rect((0.56, 2.40), (1.75, 3.59), stroke: 1.0pt + blue_s, fill: none)
  rect((1.15, 2.40), (2.34, 3.59), stroke: (paint: org_s, thickness: 0.95pt, dash: "densely-dashed"), fill: none)
  content((1.45, 4.28), anchor: "center", tiny[输入特征图 $X$])
  content((1.45, 1.15), anchor: "center", tiny[虚线框为零填充 $p$])

  content((2.85, 2.70), anchor: "center", small[$*$])

  unit(draw, (3.12, 1.80), (5.08, 3.60),
    tiny[*滤波器 $W$* \ $K_H times K_W$ \ 跨位置共享],
    bg: blue_bg, c: blue_s, w: 0.85pt)

  line((5.14, 2.70), (5.48, 2.70), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (5.54, 1.90), (7.54, 3.50),
    tiny[*输出 $Y$* \ $H_"out" times W_"out"$],
    bg: grn_bg, c: grn_s, w: 0.85pt)

  content((3.90, 0.48), anchor: "center", tiny(text(fill: slt_s)[相邻窗口重叠，同一组权重遍历全平面]))

  // 右卡片：双层分块托普利茨稀疏矩阵乘法
  rect((8.20, 0), (17.50, 5.60), radius: 0.14, fill: slt_bg, stroke: 0.8pt + blue_s)
  content((12.85, 5.14), anchor: "center", small(text(fill: blue_s)[*双层分块托普利茨矩阵乘 $"vec"(Y) = T(W)"vec"(X)$*]))

  // 4x9 托普利茨矩阵（3x3 输入与 2x2 核 -> 2x2 输出）
  let ox = 8.50
  let oy = 1.92
  let cw = 0.59
  let ch = 0.58
  let rows = (
    ("w0", "w1", "0", "w2", "w3", "0", "0", "0", "0"),
    ("0", "w0", "w1", "0", "w2", "w3", "0", "0", "0"),
    ("0", "0", "0", "w0", "w1", "0", "w2", "w3", "0"),
    ("0", "0", "0", "0", "w0", "w1", "0", "w2", "w3"),
  )
  for r in range(4) {
    for c in range(9) {
      let val = rows.at(r).at(c)
      let x0 = ox + c * cw
      let y0 = oy + (3 - r) * ch
      let is_nz = val != "0"
      rect((x0, y0), (x0 + cw, y0 + ch),
        fill: if is_nz { blue_bg } else { white },
        stroke: 0.5pt + slt_s)
      content((x0 + cw / 2, y0 + ch / 2), anchor: "center",
        tiny(if is_nz { text(fill: blue_s)[#val] } else { text(fill: slt_s)[0] }))
    }
  }
  content((ox + 4.5 * cw, 1.48), anchor: "center", tiny[稀疏矩阵 $T(W) in RR^(4 times 9)$（对角权重平移）])

  content((14.12, 3.08), anchor: "center", small[$dot$])

  unit(draw, (14.42, 1.72), (15.48, 4.44),
    tiny[$x_0$ \ $x_1$ \ $dots.v$ \ $x_8$],
    bg: white, c: slt_s, w: 0.75pt)

  content((15.78, 3.08), anchor: "center", small[$=$])

  unit(draw, (16.08, 2.04), (17.16, 4.12),
    tiny[$y_0$ \ $y_1$ \ $y_2$ \ $y_3$],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  content((12.85, 0.48), anchor: "center", tiny(text(fill: org_s)[直接构造 $T(W)$ 含海量结构零，工程上改作稠密窗口重组]))
})
