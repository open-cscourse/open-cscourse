// 多层感知机的前向激活缓存与反向传播误差信号递推数据流图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 顶部前向传播通道标签
  content((0.05, 5.55), anchor: "west", text(fill: accent)[*前向传播（自左向右求值并缓存中间量）*])

  // 四个前向节点：a^(l-1), z^(l), a^(l), L
  unit(draw, (0.00, 4.15), (2.75, 5.25),
    tiny[*前层激活 $a^{(l-1)}$*\ 维度 $d_{l-1}$],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (3.75, 4.15), (6.85, 5.25),
    tiny[*预激活 $z^{(l)}$*\ $z^{(l)} = W^{(l)} a^{(l-1)} + b^{(l)}$],
    new: true, w: 0.85pt)

  unit(draw, (7.85, 4.15), (10.75, 5.25),
    tiny[*本层激活 $a^{(l)}$*\ $a^{(l)} = sigma(z^{(l)})$],
    new: true, w: 0.85pt)

  unit(draw, (11.55, 4.15), (W, 5.25),
    tiny[*标量损失 $cal(L)$*\ 后继层复合求值],
    bg: white, c: ink, w: 0.8pt)

  line((2.75, 4.70), (3.75, 4.70), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.25, 4.98), anchor: "center", tiny[$W^{(l)}, b^{(l)}$])
  line((6.85, 4.70), (7.85, 4.70), stroke: 0.9pt + accent, mark: arrow(accent))
  content((7.35, 4.98), anchor: "center", tiny[$sigma(dot)$])
  line((10.75, 4.70), (11.55, 4.70), stroke: 0.9pt + accent, mark: arrow(accent))
  content((11.15, 4.98), anchor: "center", tiny[层 $l+1..L$])

  // 中间缓存虚线向下喂给反向计算
  unit(draw, (1.15, 2.75), (3.65, 3.62),
    tiny[*前向激活缓存*\ 保存 $a^{(l-1)}$ 供求 $nabla_(W) cal(L)$],
    bg: grey.lighten(35%), c: ink.lighten(30%), w: 0.75pt)
  line((1.38, 4.15), (2.00, 3.62), stroke: (paint: ink.lighten(20%), thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))

  unit(draw, (5.55, 2.75), (8.45, 3.62),
    tiny[*预激活导数缓存*\ 保存 $sigma'(z^{(l)})$ 供逐元素相乘],
    bg: grey.lighten(35%), c: ink.lighten(30%), w: 0.75pt)
  line((5.55, 4.15), (6.60, 3.62), stroke: (paint: ink.lighten(20%), thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))

  // 底部反向传播通道
  content((0.05, 2.35), anchor: "west", text(fill: warn)[*反向传播（自右向左递推误差信号并产出参数梯度）*])

  unit(draw, (10.90, 0.95), (W, 2.05),
    tiny[*上游梯度*\ $g^{(l)} = (partial cal(L)) / (partial a^{(l)})$],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (6.55, 0.95), (9.95, 2.05),
    tiny[*本层误差信号 $delta^{(l)}$*\ $delta^{(l)} = g^{(l)} dot.o sigma'(z^{(l)})$],
    bg: warn.lighten(91%), c: warn, w: 0.85pt)

  unit(draw, (3.25, 0.95), (5.85, 2.05),
    tiny[*权重与偏置梯度*\ $nabla_(W^{(l)}) = delta^{(l)} (a^{(l-1)})^top$\ $nabla_(b^{(l)}) = delta^{(l)}$],
    bg: white, c: accent, w: 0.85pt)

  unit(draw, (0.00, 0.95), (2.55, 2.05),
    tiny[*传向前层梯度*\ $(W^{(l)})^top delta^{(l)}$],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  // 反向箭头与缓存汇入箭头
  line((10.90, 1.50), (9.95, 1.50), stroke: 0.9pt + warn, mark: arrow(warn))
  line((7.30, 2.75), (8.05, 2.05), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.55, 1.50), (5.85, 1.50), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.40, 2.75), (4.15, 2.05), stroke: 0.8pt + ink, mark: arrow(ink))
  // 从 delta^(l) 绕到底部传给前层 (W^(l))^T delta^(l)
  line((8.25, 0.95), (8.25, 0.62), (1.28, 0.62), (1.28, 0.95), stroke: 0.85pt + warn, mark: arrow(warn))
  content((4.75, 0.42), anchor: "center", tiny(text(fill: warn)[左乘转置权重矩阵 $(W^{(l)})^top$ 继续向第 $l-1$ 层回传]))

  content((W / 2, 0.05), anchor: "center",
    small[训练期前向传播必须驻留各层激活缓存以换取 $O(1)$ 次反向矩阵乘，这也是训练显存远高于推理显存的根源])
})
