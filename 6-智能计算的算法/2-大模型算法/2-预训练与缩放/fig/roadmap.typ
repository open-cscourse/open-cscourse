// 6.2.2 预训练与缩放开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.30
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 14.20 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*问题起点（承接 6.1 神经网络训练与 6.2.1 Transformer 结构）*\
      #small[单任务监督学习受困于标注稀缺与分布局限，海量无标注预训练则需解决范式统一、算力最优分配与大规模收敛稳定]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、预训练范式演进], [*从掩码理解到自回归基座*],
      [静态词向量与双向掩码 BERT \ T5 跨度去噪与 GPT 因果预测 \ 上下文学习、思维链与涌现度量]),
    (1 * (bw + gap), [二、神经缩放与算力分配], [*缩放定律与推理感知权衡*],
      [稠密训练算力近似 $C approx 6 N D$ \ Kaplan 幂律与 Chinchilla 最优 \ 摊薄在线推理的过度训练小模型]),
    (2 * (bw + gap), [三、开源基座预训练工程], [*数据配方、调度与数值稳定*],
      [多源配比、序列打包与退火上采样 \ WSD 三阶段分支续训学习率调度 \ 损失尖峰抑制、QK-Norm 与 z-loss]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.82), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([定量\ 缩放], [工程\ 落地])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.32), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.82), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.50), anchor: "east", tiny[输出通用预训练基座模型])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.2.3 至 6.2.5 模型结构与后训练对齐及 8.1 大模型训练系统*\
      #small[预训练规律指导高效注意力与混合专家架构演进，并为监督微调、强化学习对齐及多机分布式并行奠定底座]],
    new: false, w: 0.85pt)
})
