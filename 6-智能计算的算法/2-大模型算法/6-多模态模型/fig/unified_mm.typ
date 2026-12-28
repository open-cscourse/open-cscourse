// 6.2.6 多模态理解与生成一体化的三条前沿技术路线对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.42
  let gap = 0.48
  let W = 3 * cw + 2 * gap  // 14.22 cm

  // 列 1 离散码本纯自回归路线
  let x1 = 0
  rect((x1, 0.08), (x1 + cw, 5.75), radius: 0.12, stroke: 0.75pt + ink.lighten(35%), fill: grey.lighten(60%))
  content((x1 + cw / 2, 5.44), anchor: "center", small(text(fill: accent)[*路线一 离散码本纯自回归*]))

  unit(draw, (x1 + 0.20, 3.92), (x1 + cw - 0.20, 5.10),
    align(center)[*VQ-VAE 视觉分词*\
      #tiny[图像量化为离散码本下标]\
      #tiny[与文本并入同一离散词表]],
    bg: white)
  line((x1 + cw / 2, 3.92), (x1 + cw / 2, 3.52), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (x1 + 0.20, 2.24), (x1 + cw - 0.20, 3.50),
    align(center)[*单一自回归骨干*\
      #tiny[图文统一施加因果掩码]\
      #tiny[单一“下一词元”交叉熵]],
    new: true)
  line((x1 + cw / 2, 2.24), (x1 + cw / 2, 1.84), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1 + 0.20, 0.30), (x1 + cw - 0.20, 1.82),
    align(center)[*VQ 解码还原像素*\
      #tiny[优势为架构与训练极简统一]\
      #tiny[受限于量化失真与串行步数]],
    bg: grey.lighten(30%))

  // 列 2 自回归加连续流匹配混合路线
  let x2 = cw + gap
  rect((x2, 0.08), (x2 + cw, 5.75), radius: 0.12, stroke: 0.75pt + accent, fill: accent.lighten(95%))
  content((x2 + cw / 2, 5.44), anchor: "center", small(text(fill: accent)[*路线二 自回归加连续扩散*]))

  unit(draw, (x2 + 0.20, 3.92), (x2 + cw - 0.20, 5.10),
    align(center)[*离散与连续表示并存*\
      #tiny[文本查表，生成走连续潜块]\
      #tiny[或按理解与生成解耦编码器]],
    bg: white)
  line((x2 + cw / 2, 3.92), (x2 + cw / 2, 3.52), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x2 + 0.20, 2.24), (x2 + cw - 0.20, 3.50),
    align(center)[*混合掩码共享骨干*\
      #tiny[文本段施加下三角因果掩码]\
      #tiny[图像块段施加块内双向注意]],
    new: true)
  line((x2 + cw / 2, 2.24), (x2 + cw / 2, 1.84), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x2 + 0.20, 0.30), (x2 + cw - 0.20, 1.82),
    align(center)[*交叉熵加流匹配目标*\
      #tiny[文本算交叉熵，图像算流匹配]\
      #tiny[兼顾语言推理与高保真生成]],
    bg: okcol.lighten(90%), c: okcol)

  // 列 3 原生端到端音视频全模态路线
  let x3 = 2 * (cw + gap)
  rect((x3, 0.08), (x3 + cw, 5.75), radius: 0.12, stroke: 0.75pt + warn.lighten(25%), fill: warn.lighten(95%))
  content((x3 + cw / 2, 5.44), anchor: "center", small(text(fill: warn)[*路线三 原生端到端全模态*]))

  unit(draw, (x3 + 0.20, 3.92), (x3 + cw - 0.20, 5.10),
    align(center)[*流式音视频交错输入*\
      #tiny[视频帧、连续语音与文本]\
      #tiny[按统一时间轴交错送入模型]],
    bg: white)
  line((x3 + cw / 2, 3.92), (x3 + cw / 2, 3.52), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (x3 + 0.20, 2.24), (x3 + cw - 0.20, 3.50),
    align(center)[*思考与发声双模块协同*\
      #tiny[主干统一跨模态推理与文本]\
      #tiny[流式声学头并发解码语音码]],
    bg: warn.lighten(90%), c: warn)
  line((x3 + cw / 2, 2.24), (x3 + cw / 2, 1.84), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (x3 + 0.20, 0.30), (x3 + cw - 0.20, 1.82),
    align(center)[*低延迟文本语音双输出*\
      #tiny[免除识别加合成级联延迟]\
      #tiny[保留语调情绪与实时交互]],
    bg: white)
})
