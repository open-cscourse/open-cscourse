// 6.2.6 图 2 双塔跨模态对比学习的温度缩放余弦相似度矩阵与损失函数解耦。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧双塔编码器
  box_node(draw, (0.0, 3.45), (3.85, 5.05),
    [图像编码器 $f_theta$\
      #small[$L_2$ 归一化得 $hat(u)_i$]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  box_node(draw, (0.0, 1.25), (3.85, 2.85),
    [文本编码器 $g_phi$\
      #small[$L_2$ 归一化得 $hat(v)_j$]],
    fill_c: green_fill, stroke_c: green_stroke)

  line((3.85, 4.25), (4.65, 4.25), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))
  line((1.92, 2.85), (1.92, 3.15), stroke: (paint: grey_stroke, thickness: 0.65pt, dash: "dashed"))
  line((3.85, 2.05), (4.65, 2.05), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  // 中间 4x4 余弦相似度方阵 (5.30..11.50, 1.25..5.05)
  let mx = 5.35
  let my = 1.25
  let mw = 1.52
  let mh = 0.95
  for c in range(4) {
    let j = c + 1
    content((mx + (c + 0.5) * mw - 0.05, 5.42), anchor: "center", small[$hat(v)_#j$])
  }
  for r in range(4) {
    let i = r + 1
    let y0 = my + (3 - r) * mh
    content((4.95, y0 + (mh - 0.08) / 2), anchor: "center", small[$hat(u)_#i$])
    for c in range(4) {
      let j = c + 1
      let x0 = mx + c * mw
      let is_diag = (i == j)
      rect((x0, y0), (x0 + mw - 0.10, y0 + mh - 0.08),
        radius: 0.08,
        fill: if is_diag { blue_fill } else { grey_fill },
        stroke: if is_diag { 0.95pt + blue_stroke } else { 0.65pt + grey_stroke.lighten(25%) })
      content((x0 + (mw - 0.10) / 2, y0 + (mh - 0.08) / 2), anchor: "center",
        small(if is_diag { text(fill: blue_stroke)[$S_(#i #j)$ 正] } else { [$S_(#i #j)$ 负] }))
    }
  }
  content((8.35, 0.68), anchor: "center", small[相似度矩阵 $S_(i j) = (hat(u)_i^top hat(v)_j) \/ tau$])

  // 右侧两种对比损失对照
  line((11.45, 4.10), (12.15, 4.10), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))
  line((11.45, 2.15), (12.15, 2.15), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (12.15, 3.30), (17.75, 5.05),
    [CLIP 对称 InfoNCE\
      #small[沿行与列双向全局 Softmax]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  box_node(draw, (12.15, 1.25), (17.75, 3.00),
    [SigLIP 成对二元损失\
      #small[$B^2$ 项独立 Sigmoid 免同步]],
    fill_c: orange_fill, stroke_c: orange_stroke)
})
