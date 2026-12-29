// 6.2.6 图 3 视觉语言理解大模型的三类模态桥接拓扑演进对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 第一行 层间门控交叉注意力 (Flamingo)
  box_node(draw, (0.0, 4.70), (3.80, 6.25),
    [门控交叉注意力\
      #small[Flamingo]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((3.80, 5.47), (4.45, 5.47), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  box_node(draw, (4.45, 4.70), (8.85, 6.25),
    [重采样器浓缩特征\
      #small[定长视觉摘要]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((8.85, 5.47), (9.50, 5.47), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  box_node(draw, (9.50, 4.70), (17.35, 6.25),
    [插入冻结语言模型层间\
      #small[零初值 $tanh(alpha)$ 门控恒等起步]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  // 第二行 查询变换瓶颈前缀 (BLIP-2 Q-Former)
  box_node(draw, (0.0, 2.50), (3.80, 4.05),
    [查询变换瓶颈\
      #small[BLIP-2]],
    fill_c: orange_fill, stroke_c: orange_stroke)
  line((3.80, 3.27), (4.45, 3.27), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (4.45, 2.50), (8.85, 4.05),
    [Q-Former 查询器\
      #small[$32$ 个可学习查询]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((8.85, 3.27), (9.50, 3.27), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (9.50, 2.50), (17.35, 4.05),
    [萃取低维视觉前缀输入\
      #small[省词元但损密集文字细节]],
    fill_c: orange_fill, stroke_c: orange_stroke)

  // 第三行 轻量 MLP 直接拼接序列 (LLaVA / InternVL / Qwen-VL)
  box_node(draw, (0.0, 0.30), (3.80, 1.85),
    [轻量 MLP 直连\
      #small[主流收敛路线]],
    fill_c: blue_fill, stroke_c: blue_stroke)
  line((3.80, 1.07), (4.45, 1.07), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  box_node(draw, (4.45, 0.30), (8.85, 1.85),
    [像素重排加 MLP\
      #small[对齐隐藏维 $d_("LLM")$]],
    fill_c: green_fill, stroke_c: green_stroke)
  line((8.85, 1.07), (9.50, 1.07), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  box_node(draw, (9.50, 0.30), (17.35, 1.85),
    [与文本嵌入拼接统一序列\
      #small[全层因果自注意力深度融合]],
    fill_c: blue_fill, stroke_c: blue_stroke)
})
