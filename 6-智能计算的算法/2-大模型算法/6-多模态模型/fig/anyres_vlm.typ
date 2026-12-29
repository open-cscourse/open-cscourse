// 6.2.6 图 4 任意宽高比动态高分辨率切图、像素重排压缩与词元序列拼接架构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左列 动态高清切图与缩略图
  box_node(draw, (0.0, 3.85), (4.25, 5.55),
    [动态网格高清切图\
      #small[匹配 $(g_h, g_w)$ 局部子图]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  box_node(draw, (0.0, 1.75), (4.25, 3.35),
    [降采样全局缩略图\
      #small[保留跨块宏观构图]],
    fill_c: green_fill, stroke_c: green_stroke)

  line((4.25, 4.70), (5.05, 4.70), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))
  line((4.25, 2.55), (5.05, 4.30), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  // 中列 共享 ViT、像素重排与文本分支
  box_node(draw, (5.05, 3.85), (10.15, 5.55),
    [共享 ViT 并行编码\
      #small[单块输出 $1024$ 个视觉词元]],
    fill_c: grey_fill, stroke_c: grey_stroke)

  line((7.60, 3.85), (7.60, 3.25), stroke: 0.85pt + orange_stroke, mark: arrow(orange_stroke))

  box_node(draw, (5.05, 1.65), (10.15, 3.25),
    [$2 times 2$ 像素重排加 MLP\
      #small[折叠通道压缩 4 倍至单块 $256$ 个]],
    fill_c: orange_fill, stroke_c: orange_stroke)

  box_node(draw, (5.05, 0.15), (10.15, 1.25),
    [文本指令分词嵌入序列],
    fill_c: grey_fill, stroke_c: grey_stroke)

  line((10.15, 2.45), (11.05, 4.35), stroke: 0.85pt + blue_stroke, mark: arrow(blue_stroke))
  line((10.15, 0.70), (11.05, 3.95), stroke: 0.85pt + grey_stroke, mark: arrow(grey_stroke))

  // 右列 统一词元流与自回归推理
  box_node(draw, (11.05, 3.55), (17.75, 5.55),
    [统一序列拼接输入\
      #small[$(g_h g_w + 1) times 256$ 视觉词元拼文本]],
    fill_c: blue_fill, stroke_c: blue_stroke)

  line((14.40, 3.55), (14.40, 2.75), stroke: 0.85pt + green_stroke, mark: arrow(green_stroke))

  box_node(draw, (11.05, 0.85), (17.75, 2.75),
    [自回归大语言模型骨干\
      #small[全层因果自注意力联合推理并解码]],
    fill_c: green_fill, stroke_c: green_stroke)
})
