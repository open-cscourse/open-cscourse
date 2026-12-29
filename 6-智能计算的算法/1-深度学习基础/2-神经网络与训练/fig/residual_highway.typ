#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box-node(draw, (0.0, 2.55), (3.1, 4.05),
    small[块输入\ $x^{(l)}$], bg: white, c: ink, w: 0.85pt)

  // Forward identity shortcut
  line((3.1, 3.3), (3.85, 3.3))
  line((3.85, 3.3), (3.85, 5.25), (12.2, 5.25), (12.2, 3.72),
    stroke: 1.3pt + accent, mark: arrow(accent))
  content((8.0, 5.62), anchor: "center", small(text(fill: accent)[前向恒等快捷支路 $+x^{(l)}$]))

  // Residual nonlinear branch
  line((3.85, 3.3), (4.85, 3.3), stroke: 0.9pt + ink, mark: arrow(ink))
  box-node(draw, (4.85, 2.35), (10.75, 4.25),
    small[非线性残差分支 $F(x^{(l)})$\ 归一化 $->$ 线性投影 $->$ 激活],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)
  line((10.75, 3.3), (11.78, 3.3), stroke: 0.9pt + ink, mark: arrow(ink))

  circle((12.2, 3.3), radius: 0.42, fill: white, stroke: 1.0pt + accent)
  content((12.2, 3.3), anchor: "center", [$+$])

  line((12.62, 3.3), (13.8, 3.3), stroke: 0.95pt + accent, mark: arrow(accent))
  box-node(draw, (13.8, 2.55), (17.4, 4.05),
    small[块输出\ $x^{(l+1)}$], bg: white, c: accent, w: 0.85pt)

  // Backward unimpeded gradient highway
  line((15.6, 2.55), (15.6, 1.05), (1.55, 1.05), (1.55, 2.55),
    stroke: (paint: bad, thickness: 1.15pt, dash: "dashed"), mark: arrow(bad))

  box-node(draw, (3.4, 0.35), (13.8, 1.75),
    tiny[反向无损梯度通路：$nabla_(x^{(l)}) cal(L) = nabla_(x^{(l+1)}) cal(L) (I + partial F / partial x^{(l)})$\ 单位阵 $I$ 使顶层梯度绕过衰减分支直达浅层],
    bg: bad.lighten(94%), c: bad, w: 0.8pt)
})
