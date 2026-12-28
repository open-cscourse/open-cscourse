// 6.1.5 序列与图模型开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.30
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 14.20 cm

  unit(draw, (0, 5.10), (W, 6.05),
    align(center)[*问题起点（承接 6.1.2 多层感知机与 6.1.4 卷积神经网络）*\
      #small[全连接层受限于固定输入维度，局部卷积受限于规则网格与有限感受野，难以建模变长因果序列与任意拓扑图]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、跨时间步共享状态], [*循环网络与时间反向传播*],
      [自回归分解与稠密词嵌入 \ Elman 循环递推、双向与深层 \ BPTT 雅可比连乘与梯度病态 \ 梯度范数裁剪与串行依赖瓶颈]),
    (1 * (bw + gap), [二、受控记忆与动态寻址], [*门控循环与序列到序列*],
      [LSTM 加性记忆通路与三门控 \ GRU 门控合并与融合矩阵乘 \ 编码解码架构与束搜索解码 \ 软对齐注意力破除定长瓶颈]),
    (2 * (bw + gap), [三、推广至非欧拓扑结构], [*图神经网络与深度推荐*],
      [图表示与节点置换对称约束 \ 消息传递框架、GCN 与 GAT \ 多层堆叠引发的过平滑机理 \ 稀疏嵌入表查找与双塔推荐]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.24), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.78), (x + bw, 3.98),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([缓解长程\ 梯度衰减], [突破一维\ 链式拓扑])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.36), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_mid = 1 * (bw + gap) + bw / 2
  let x_last = 2 * (bw + gap) + bw / 2
  line((x_mid, 1.78), (x_mid, 1.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_mid - 0.12, 1.47), anchor: "east", tiny[抛弃串行循环迈向全并行注意力])
  line((x_last, 1.78), (x_last, 1.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.12, 1.47), anchor: "east", tiny[不规则稀疏访存需求])

  unit(draw, (0, 0.08), (W, 1.14),
    align(center)[*衔接后续章节（6.2.1 Transformer 结构与第 7 章智能计算系统）*\
      #small[软对齐注意力直接催生全并行自注意力大模型，图消息传递与大嵌入表随机查表驱动稀疏访存系统优化]],
    new: false, w: 0.85pt)
})
