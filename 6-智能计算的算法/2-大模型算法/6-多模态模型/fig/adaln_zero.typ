// 6.2.6 图 5 扩散 Transformer 的零初始化自适应层归一化（adaLN-Zero）恒等起步回路。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部残差恒等旁路
  line((1.25, 4.00), (1.25, 5.05), stroke: 0.85pt + grey_stroke)
  line((1.25, 5.05), (14.70, 5.05), stroke: 0.85pt + grey_stroke)
  line((14.70, 5.05), (14.70, 3.68), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))
  content((7.95, 5.42), anchor: "center", small[恒等残差旁路 $h$])

  // 主干前向路径 (y: 2.55..4.00)
  box_node(draw, (0.0, 2.65), (2.50, 4.00),
    [潜块输入 $h$],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((2.50, 3.32), (3.15, 3.32), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  box_node(draw, (3.15, 2.50), (7.65, 4.15),
    [无参数层归一化与调制\
      #small[$(1 + tilde(gamma)) dot.o "LN"(h) + beta$]],
    fill_c: blue_fill, stroke_c: blue_stroke)
  line((7.65, 3.32), (8.30, 3.32), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  box_node(draw, (8.30, 2.50), (11.45, 4.15),
    [注意力或前馈\
      #small[子层变换 $f(dot)$]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((11.45, 3.32), (12.10, 3.32), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  box_node(draw, (12.10, 2.50), (14.15, 4.15),
    [门控缩放\
      #small[$alpha dot.o f(dot)$]],
    fill_c: green_fill, stroke_c: green_stroke)
  line((14.15, 3.32), (14.38, 3.32), stroke: 0.85pt + green_stroke)

  // 残差相加节点与输出
  circle((14.70, 3.32), radius: 0.32, fill: white, stroke: 0.85pt + ink)
  content((14.70, 3.32), anchor: "center", [$+$])
  line((15.02, 3.32), (15.50, 3.32), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  box_node(draw, (15.50, 2.65), (17.75, 4.00),
    [残差输出 $h'$],
    fill_c: green_fill, stroke_c: green_stroke)

  // 底部时间步与条件零初始化调制支路
  box_node(draw, (0.40, 0.25), (5.20, 1.75),
    [时间步 $t$ 与条件嵌入 $c$\
      #small[相加构成条件向量 $y$]],
    fill_c: orange_fill, stroke_c: orange_stroke)
  line((5.20, 1.00), (6.00, 1.00), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (6.00, 0.25), (13.60, 1.75),
    [全零初始化线性回归层 $W_("mod") = 0, b_("mod") = 0$\
      #small[第 $0$ 步恒输出 $tilde(gamma) = 0, beta = 0, alpha = 0$，残差块精确恒等]],
    fill_c: orange_fill, stroke_c: orange_stroke)

  line((6.90, 1.75), (5.40, 2.50), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))
  line((12.40, 1.75), (13.12, 2.50), stroke: (paint: orange_stroke, thickness: 0.85pt, dash: "dashed"), mark: arrow(orange_stroke))
})
