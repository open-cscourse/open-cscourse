#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Forward lane
  content((0.0, 7.15), anchor: "west", text(fill: accent)[前向传播求值])

  box-node(draw, (0.0, 5.45), (3.4, 6.75),
    tiny[前层激活\ $a^{(l-1)}$], bg: white, c: accent, w: 0.85pt)

  box-node(draw, (4.7, 5.45), (9.0, 6.75),
    tiny[预激活求值\ $z^{(l)} = W^{(l)} a^{(l-1)} + b^{(l)}$],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  box-node(draw, (10.3, 5.45), (14.1, 6.75),
    tiny[非线性激活\ $a^{(l)} = sigma(z^{(l)})$],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  box-node(draw, (15.3, 5.45), (18.0, 6.75),
    tiny[标量损失\ $cal(L)$], bg: white, c: ink, w: 0.85pt)

  line((3.4, 6.1), (4.7, 6.1), stroke: 0.9pt + accent, mark: arrow(accent))
  content((4.05, 6.42), anchor: "center", tiny[$W^{(l)}, b^{(l)}$])
  line((9.0, 6.1), (10.3, 6.1), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.65, 6.42), anchor: "center", tiny[$sigma(dot)$])
  line((14.1, 6.1), (15.3, 6.1), stroke: 0.9pt + accent, mark: arrow(accent))

  // Middle cache boxes
  box-node(draw, (0.5, 3.45), (4.6, 4.55),
    tiny[显存缓存 $a^{(l-1)}$], bg: grey.lighten(35%), c: ink.lighten(25%), w: 0.75pt)
  line((1.7, 5.45), (2.3, 4.55), stroke: (paint: ink.lighten(15%), thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))

  box-node(draw, (5.8, 3.45), (10.4, 4.55),
    tiny[显存缓存局部导数 $sigma'(z^{(l)})$], bg: grey.lighten(35%), c: ink.lighten(25%), w: 0.75pt)
  line((7.1, 5.45), (7.9, 4.55), stroke: (paint: ink.lighten(15%), thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))

  // Backward lane
  content((18.0, 2.88), anchor: "east", text(fill: bad)[反向链式法则递推])

  box-node(draw, (14.4, 1.25), (18.0, 2.55),
    tiny[上游梯度\ $g^{(l)} = nabla_(a^{(l)}) cal(L)$],
    bg: bad.lighten(94%), c: bad, w: 0.85pt)

  box-node(draw, (8.6, 1.25), (13.3, 2.55),
    tiny[本层误差信号\ $delta^{(l)} = g^{(l)} dot.o sigma'(z^{(l)})$],
    bg: bad.lighten(91%), c: bad, w: 0.9pt)

  box-node(draw, (3.8, 1.25), (7.6, 2.55),
    tiny[参数外积梯度\ $delta^{(l)} (a^{(l-1)})^top$],
    bg: white, c: accent, w: 0.85pt)

  box-node(draw, (0.0, 1.25), (3.0, 2.55),
    tiny[回传前层\ $(W^{(l)})^top delta^{(l)}$],
    bg: bad.lighten(94%), c: bad, w: 0.85pt)

  line((14.4, 1.9), (13.3, 1.9), stroke: 0.95pt + bad, mark: arrow(bad))
  line((8.3, 3.45), (10.3, 2.55), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.6, 1.9), (7.6, 1.9), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.55, 3.45), (5.1, 2.55), stroke: 0.8pt + ink, mark: arrow(ink))

  line((10.95, 1.25), (10.95, 0.55), (1.5, 0.55), (1.5, 1.25), stroke: 0.9pt + bad, mark: arrow(bad))
  content((6.2, 0.22), anchor: "center", tiny(text(fill: bad)[左乘局部雅可比 $(W^{(l)})^top$ 继续向浅层连乘回传]))
})
