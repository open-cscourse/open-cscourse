// 6.2.6 多模态模型开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.1.4、6.1.6 与 6.2.1 至 6.2.5）*\
      #small[连续高维感知信号（图像、音频、视频）如何与离散自回归大语言模型在统一语义空间内对齐理解并协同生成]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、视觉词元与对齐], [*ViT 与跨模态对比*],
      [图像分块投影词元序列 \ Swin 移位窗口分层架构 \ CLIP 与 SigLIP 对比损失]),
    (1 * (bw + gap), [二、模态桥接与理解], [*视觉语言大模型*],
      [交叉注意力与投影拼接 \ 动态高分辨率切图重排 \ 音视频时空词元接入]),
    (2 * (bw + gap), [三、条件扩散骨干], [*扩散 Transformer*],
      [潜空间分块与缩放规律 \ adaLN-Zero 零初值调制 \ MMDiT 双流联合注意力]),
    (3 * (bw + gap), [四、理解生成统一], [*全模态一体化前沿*],
      [离散视觉码本纯自回归 \ 自回归加连续流匹配 \ 原生端到端音视频交互]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([语义\ 桥接], [条件\ 生成], [架构\ 统一])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[高维长序列算力开销])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*收束 6.2 大模型算法并引出 6.3 模型压缩与高效模型*\
      #small[高分辨率长视频海量词元与多步扩散采样带来显著显存算力开销，直接催生量化、蒸馏与高效生成模型研究]],
    new: false, w: 0.85pt)
})
