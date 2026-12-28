// 6.1.2 神经网络与训练开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.28
  let gap = 0.56
  let W = 3 * bw + 2 * gap  // 13.96 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.1.1 线性模型与梯度下降）*\
      #small[单层线性分类器无法切分异或等非线性决策边界，纯粹堆叠多层线性变换又会退化回单层线性映射]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、赋予非线性表达力], [*多层感知机与非线性激活*],
      [线性坍缩证明与隐藏空间折叠 \ Sigmoid、ReLU、GELU 与 SwiGLU \ 万能近似定理与深度参数效率]),
    (1 * (bw + gap), [二、求解深层参数梯度], [*反向传播、训练与初始化*],
      [链式法则与误差信号反向递推 \ 前向激活缓存复用与训练流程 \ Xavier 与 Kaiming 方差守恒初始化]),
    (2 * (bw + gap), [三、稳固深层优化与泛化], [*归一化、残差与随机失活*],
      [批归一化、层归一化与 RMSNorm \ 残差跳层连接与恒等梯度通路 \ 倒数缩放随机失活与特征学习]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([误差\ 递推], [稳态\ 正则])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[输出梯度与稳定损失曲面])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.1.3 优化器、6.1.4 至 6.1.6 领域网络架构与 7.2.2 自动微分*\
      #small[反向传播计算出的参数梯度直接交由自适应优化器更新，归一化、残差与门控前馈块贯穿现代深度模型]],
    new: false, w: 0.85pt)
})
