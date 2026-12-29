// 6.2.6 图 7 多模态理解与生成一体化的三类架构范式对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 第一行 离散视觉码本纯自回归路线
  box_node(draw, (0.0, 4.70), (4.25, 6.25),
    [离散码本自回归\
      #small[Chameleon / Emu3]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((4.25, 5.47), (4.90, 5.47), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  box_node(draw, (4.90, 4.70), (10.35, 6.25),
    [VQ-VAE 量化为码本下标\
      #small[图文共用离散词表]],
    fill_c: grey_fill, stroke_c: grey_stroke)
  line((10.35, 5.47), (11.00, 5.47), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  box_node(draw, (11.00, 4.70), (17.35, 6.25),
    [单一因果交叉熵目标\
      #small[管线极简但有量化损耗]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  // 第二行 自回归加连续流匹配混合路线
  box_node(draw, (0.0, 2.50), (4.25, 4.05),
    [自回归加流匹配\
      #small[Transfusion / Janus]],
    fill_c: blue_fill, stroke_c: blue_stroke)
  line((4.25, 3.27), (4.90, 3.27), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))

  box_node(draw, (4.90, 2.50), (10.35, 4.05),
    [共享骨干混合注意力掩码\
      #small[文本因果，潜块双向]],
    fill_c: blue_fill, stroke_c: blue_stroke)
  line((10.35, 3.27), (11.00, 3.27), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  box_node(draw, (11.00, 2.50), (17.35, 4.05),
    [交叉熵加流匹配双损失\
      #small[兼顾推理与高保真生成]],
    fill_c: green_fill, stroke_c: green_stroke)

  // 第三行 原生端到端流式全模态路线
  box_node(draw, (0.0, 0.30), (4.25, 1.85),
    [原生流式全模态\
      #small[GPT-4o / Qwen-Omni]],
    fill_c: orange_fill, stroke_c: orange_stroke)
  line((4.25, 1.07), (4.90, 1.07), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (4.90, 0.30), (10.35, 1.85),
    [统一时间轴交错流式输入\
      #small[视频、语音与文本同步]],
    fill_c: orange_fill, stroke_c: orange_stroke)
  line((10.35, 1.07), (11.00, 1.07), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (11.00, 0.30), (17.35, 1.85),
    [并发解码文本与语音码\
      #small[免级联延迟并保留语调]],
    fill_c: orange_fill, stroke_c: orange_stroke)
})
