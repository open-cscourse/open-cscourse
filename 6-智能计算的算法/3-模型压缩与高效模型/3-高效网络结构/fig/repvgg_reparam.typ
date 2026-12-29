// RepVGG 训练期三分支残差拓扑向推理期单一密集 3x3 卷积的结构重参数化合并。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：训练态三分支并行块
  rect((0, 0), (7.50, 6.20), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((3.75, 5.78), anchor: "center", small[训练态三分支并行残差块])

  box_node(draw, (2.15, 4.65), (5.35, 5.40), small[输入特征 $X$], bg: white, c: slt_s)
  line((2.85, 4.65), (1.40, 4.05), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
  line((3.75, 4.65), (3.75, 4.05), stroke: 0.8pt + org_s, mark: arrow(org_s))
  line((4.65, 4.65), (6.10, 4.05), stroke: 0.8pt + grn_s, mark: arrow(grn_s))

  box_node(draw, (0.30, 2.35), (2.50, 4.05), small[$3 times 3$ 卷积\ + BN], bg: blue_bg, c: blue_s)
  box_node(draw, (2.68, 2.35), (4.82, 4.05), small[$1 times 1$ 卷积\ + BN], bg: org_bg, c: org_s)
  box_node(draw, (5.00, 2.35), (7.20, 4.05), small[恒等映射\ + BN], bg: grn_bg, c: grn_s)

  line((1.40, 2.35), (2.85, 1.60), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
  line((3.75, 2.35), (3.75, 1.60), stroke: 0.8pt + org_s, mark: arrow(org_s))
  line((6.10, 2.35), (4.65, 1.60), stroke: 0.8pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (1.35, 0.55), (6.15, 1.60), small[三路相加后接 ReLU], bg: white, c: slt_s)

  // 中间转换箭头
  line((7.65, 3.10), (8.95, 3.10), stroke: 1.1pt + grn_s, mark: arrow(grn_s))
  content((8.30, 3.65), anchor: "center", tiny[BN 折叠])
  content((8.30, 2.55), anchor: "center", tiny[补零相加])

  // 右栏：推理态单路等价合并层
  rect((9.10, 0), (16.15, 6.20), radius: 0.16, fill: slt_bg, stroke: 0.9pt + grn_s)
  content((12.62, 5.78), anchor: "center", small[推理态单路等价合并层])

  // 四个 3x3 核网格示意（单格 0.28 x 0.28）
  let s = 0.28
  let draw_k3(ox, oy, mode) = {
    for r in range(3) {
      for c in range(3) {
        let is_ctr = (r == 1 and c == 1)
        let fc = if mode == 0 { blue_bg } else if mode == 1 { if is_ctr { org_bg } else { white } } else if mode == 2 { if is_ctr { grn_bg } else { white } } else { grn_bg }
        let sc = if mode == 0 { blue_s } else if mode == 1 { org_s } else if mode == 2 { grn_s } else { grn_s }
        rect((ox + c * s, oy + r * s), (ox + (c + 1) * s, oy + (r + 1) * s), fill: fc, stroke: 0.65pt + sc)
      }
    }
  }
  draw_k3(9.55, 4.10, 0)
  content((9.97, 3.72), anchor: "center", tiny[$W^((3))$])
  content((10.75, 4.52), anchor: "center", small[$+$])
  draw_k3(11.10, 4.10, 1)
  content((11.52, 3.72), anchor: "center", tiny[补零 $W^((1))$])
  content((12.30, 4.52), anchor: "center", small[$+$])
  draw_k3(12.65, 4.10, 2)
  content((13.07, 3.72), anchor: "center", tiny[$I^((0))$])
  content((13.85, 4.52), anchor: "center", small[$=$])
  draw_k3(14.25, 4.10, 3)
  content((14.67, 3.72), anchor: "center", tiny[$W_"eq"$])

  box_node(draw, (9.60, 0.55), (15.65, 2.95), small[单一密集 $3 times 3$ 卷积 + ReLU\ $Y = "ReLU"(X * W_"eq" + b_"eq")$\ 零分支驻留，高矩阵利用率], bg: grn_bg, c: grn_s)
})
