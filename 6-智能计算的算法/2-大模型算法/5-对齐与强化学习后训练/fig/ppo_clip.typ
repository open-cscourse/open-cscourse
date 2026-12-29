// 近端策略优化在正负优势下的非对称比率截断曲线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：正优势
  rect((0.0, 0.4), (8.4, 6.4), radius: 0.14, fill: slate_bg, stroke: 0.8pt + slate_fg)
  content((4.2, 5.85), anchor: "center", text(fill: blue_fg)[正优势 $hat(A)_t > 0$（推高优胜词元概率）])

  line((0.9, 1.8), (7.6, 1.8), stroke: 0.75pt + slate_fg, mark: arrow(slate_fg))
  line((1.2, 1.4), (1.2, 5.1), stroke: 0.75pt + slate_fg, mark: arrow(slate_fg))
  content((7.5, 1.35), anchor: "center", note[$r_t (theta)$])
  content((1.7, 5.0), anchor: "center", note[$L_t^"CLIP"$])

  line((3.0, 1.8), (3.0, 4.7), stroke: (paint: slate_fg, thickness: 0.6pt, dash: "dashed"))
  line((4.3, 1.8), (4.3, 4.7), stroke: (paint: slate_fg, thickness: 0.6pt, dash: "dashed"))
  line((5.6, 1.8), (5.6, 4.7), stroke: (paint: orange_fg, thickness: 0.7pt, dash: "dashed"))

  content((3.0, 1.35), anchor: "center", note[$1 - epsilon$])
  content((4.3, 1.35), anchor: "center", note[$1$])
  content((5.6, 1.35), anchor: "center", note[$1 + epsilon$])

  line((1.8, 2.2), (7.0, 4.8), stroke: (paint: slate_fg, thickness: 0.8pt, dash: "dashed"))
  line((1.8, 2.2), (5.6, 4.1), (7.2, 4.1), stroke: 1.6pt + blue_fg)

  content((3.1, 3.65), anchor: "center", note[保留正梯度拉回])
  content((6.45, 3.65), anchor: "center", text(size: 7.5pt, fill: orange_fg)[梯度归零阻断])

  // 右面板：负优势
  rect((9.2, 0.4), (17.6, 6.4), radius: 0.14, fill: slate_bg, stroke: 0.8pt + slate_fg)
  content((13.4, 5.85), anchor: "center", text(fill: orange_fg)[负优势 $hat(A)_t < 0$（压低劣败词元概率）])

  line((10.1, 4.6), (16.8, 4.6), stroke: 0.75pt + slate_fg, mark: arrow(slate_fg))
  line((10.4, 1.4), (10.4, 5.1), stroke: 0.75pt + slate_fg, mark: arrow(slate_fg))
  content((16.7, 5.0), anchor: "center", note[$r_t (theta)$])
  content((10.9, 5.0), anchor: "center", note[$L_t^"CLIP"$])

  line((12.2, 2.0), (12.2, 4.6), stroke: (paint: orange_fg, thickness: 0.7pt, dash: "dashed"))
  line((13.5, 2.0), (13.5, 4.6), stroke: (paint: slate_fg, thickness: 0.6pt, dash: "dashed"))
  line((14.8, 2.0), (14.8, 4.6), stroke: (paint: slate_fg, thickness: 0.6pt, dash: "dashed"))

  content((12.2, 5.0), anchor: "center", note[$1 - epsilon$])
  content((13.5, 5.0), anchor: "center", note[$1$])
  content((14.8, 5.0), anchor: "center", note[$1 + epsilon$])

  line((11.0, 3.95), (16.2, 1.75), stroke: (paint: slate_fg, thickness: 0.8pt, dash: "dashed"))
  line((11.0, 3.45), (12.2, 3.45), (16.2, 1.75), stroke: 1.6pt + orange_fg)

  content((11.55, 2.95), anchor: "center", text(size: 7.5pt, fill: orange_fg)[梯度归零保护])
  content((15.0, 3.15), anchor: "center", note[保留负梯度压回])
})
