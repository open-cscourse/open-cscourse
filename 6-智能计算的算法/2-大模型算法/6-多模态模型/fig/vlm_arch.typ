// 6.2.6 视觉语言大模型动态高分辨率切图、像素重排与词元拼接架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 第一阶段 (0..4.20) 动态高分辨率切图与缩略图
  unit(draw, (0, 3.65), (4.20, 5.48),
    align(center)[*动态高分辨率切图*\
      #tiny[按原图宽高比匹配网格 $(g_h, g_w)$]\
      #tiny[切分为 $g_h times g_w$ 张高清局部子图]\
      #tiny[保留细粒度印刷文字与图表刻度]],
    new: true)

  unit(draw, (0, 1.85), (4.20, 3.30),
    align(center)[*降采样全局缩略图*\
      #tiny[整图缩放至基准尺寸（如 $448^2$）]\
      #tiny[补充跨子图宏观构图与全局上下文]],
    bg: okcol.lighten(90%), c: okcol)

  // 局部子图与全局缩略图均送入预训练视觉编码器 ViT
  line((4.20, 4.90), (4.80, 4.90), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.20, 2.65), (4.80, 4.48), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 第二阶段 (4.80..9.20) 共享视觉编码、像素重排与投影
  unit(draw, (4.80, 4.18), (9.20, 5.48),
    align(center)[*预训练视觉编码器（ViT）*\
      #tiny[各局部子图与缩略图独立并行编码]\
      #tiny[单图输出 $(H_t / P) times (W_t / P)$ 个块向量]],
    bg: white)

  line((7.00, 4.18), (7.00, 3.66), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (4.80, 2.36), (9.20, 3.64),
    align(center)[*像素重排与两层 MLP 投影*\
      #tiny[`PixelUnshuffle` $2 times 2$ 邻块折叠通道]\
      #tiny[词元数压缩 4 倍后映射至维数 $d_("LLM")$]],
    new: true)

  line((9.20, 3.00), (9.82, 3.65), stroke: 0.85pt + accent, mark: arrow(accent))

  // 文本指令分支
  unit(draw, (4.80, 0.96), (9.20, 2.00),
    align(center)[*文本分词与词嵌入查表*\
      #tiny[用户多模态提问与系统指令词元序列]],
    bg: grey.lighten(35%))

  line((9.20, 1.48), (9.82, 2.90), stroke: 0.85pt + ink, mark: arrow(ink))

  // 第三阶段 (9.82..14.20) 统一序列拼接与自回归解码
  unit(draw, (9.82, 2.36), (14.20, 5.48),
    align(center)[*自回归大语言模型骨干*\
      #v(2pt)
      #tiny[输入拼接统一词元流]\
      #tiny[`[高清子图 | 缩略图 | 文本指令]`]\
      #v(3pt)
      #tiny[多层因果自注意力联合推理]\
      #tiny[逐词元自回归生成文本回答]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  // 底部架构路线演进对照栏
  unit(draw, (0, 0.08), (14.20, 0.72),
    align(center)[#tiny[*桥接路线演进*  从层间门控交叉注意力（Flamingo）与查询瓶颈（Q-Former），收敛至像素重排配轻量 MLP 拼接序列]],
    bg: white)
})
