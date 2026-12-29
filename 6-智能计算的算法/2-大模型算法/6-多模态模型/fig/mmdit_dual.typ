// 6.2.6 图 6 多模态扩散 Transformer（MMDiT）的参数双流解耦与序列维联合自注意力拓扑。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上支路 文本条件词元流
  box_node(draw, (0.0, 3.45), (5.05, 5.10),
    [文本条件词元流\
      #small[专属调制与 $Q_t, K_t, V_t$ 投影]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  // 下支路 图像或视频潜块流
  box_node(draw, (0.0, 0.55), (5.05, 2.20),
    [图像或视频潜块流\
      #small[专属调制与 $Q_z, K_z, V_z$ 投影]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  line((5.05, 4.27), (5.95, 3.45), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))
  line((5.05, 1.37), (5.95, 2.20), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  // 中央联合自注意力框
  box_node(draw, (5.95, 1.60), (11.80, 4.05),
    [序列维拼接联合自注意力\
      #small[拼接 $[Q_t ; Q_z], [K_t ; K_z], [V_t ; V_z]$]\
      #small[同层无掩码双向动态语义对齐]],
    fill_c: orange_fill, stroke_c: orange_stroke, w: 0.95pt)

  line((11.80, 3.45), (12.70, 4.27), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))
  line((11.80, 2.20), (12.70, 1.37), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  // 右侧双流各自专属门控前馈层
  box_node(draw, (12.70, 3.45), (17.75, 5.10),
    [文本专属门控前馈层\
      #small[独立参数适配离散文本分布]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  box_node(draw, (12.70, 0.55), (17.75, 2.20),
    [视觉专属门控前馈层\
      #small[独立参数适配连续潜块分布]],
    fill_c: blue_fill, stroke_c: blue_stroke)
})
