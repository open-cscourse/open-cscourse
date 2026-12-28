// 6.2.1 Transformer 结构开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.06
  let gap = 0.56
  let W = 4 * bw + 3 * gap // 13.92 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.1.5 循环神经网络与序列到序列模型）*\
      #small[循环隐状态逐步递推受困于线性时间依赖无法序列并行，且长距离梯度与语义信息在多步传递中严重衰减]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、打破串行瓶颈], [*缩放点积与多头注意力*],
      [查询键值投影与一步直连 \ 除以根号维数防梯度饱和 \ 多头子空间与下三角掩码]),
    (1 * (bw + gap), [二、组装深层骨干], [*残差块演进与三类架构*],
      [前置均方根归一化护梯度 \ SwiGLU 门控前馈参数账 \ 仅解码器因果架构统生成]),
    (2 * (bw + gap), [三、注入顺序偏置], [*旋转位置编码与外推*],
      [打破纯注意力置换等变性 \ 复平面旋转实现相对内积 \ 线性内插与分频波长外推]),
    (3 * (bw + gap), [四、衔接离散文本], [*分词建模与采样解码*],
      [字节对编码压缩词元序列 \ 下一词元交叉熵与困惑度 \ 温度缩放与核采样截断]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([堆叠\ 成块], [赋予\ 时序], [端到端\ 生成])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[奠定大模型算法与系统底座])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接后续算法演进（6.2.2 至 6.2.3）与软硬件系统优化（7.4.6 与 8.2）*\
      #small[支撑预训练缩放定律、键值头共享与混合专家架构，并引出片上分块注意力核函数及推理键值缓存管理]],
    new: false, w: 0.85pt)
})
