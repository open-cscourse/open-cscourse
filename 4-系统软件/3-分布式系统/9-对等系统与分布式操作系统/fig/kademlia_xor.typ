#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.6, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((4.30, 6.35), small[异或距离二叉树分桶（本机 001）])

  circle((4.30, 5.65), radius: 0.20, fill: white, stroke: 0.9pt + ink)
  line((4.14, 5.52), (2.55, 4.65), stroke: 0.9pt + ink)
  line((4.46, 5.52), (6.35, 4.65), stroke: 0.9pt + amb)
  content((3.05, 5.25), tiny[0])
  content((5.60, 5.25), tiny[1])

  box-node(draw, (4.80, 3.55), (8.20, 4.65),
    [#tiny[k 桶 2（前缀 1xx）]\ #tiny[异或距离 4..7]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  circle((2.55, 4.50), radius: 0.18, fill: white, stroke: 0.9pt + ink)
  line((2.41, 4.36), (1.45, 3.55), stroke: 0.9pt + ink)
  line((2.69, 4.36), (3.65, 3.55), stroke: 0.9pt + accent)

  box-node(draw, (2.45, 2.45), (5.45, 3.55),
    [#tiny[k 桶 1（前缀 01x）]\ #tiny[异或距离 2..3]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  circle((1.45, 3.40), radius: 0.16, fill: white, stroke: 0.9pt + ink)
  line((1.34, 3.27), (0.90, 2.45), stroke: 0.9pt + okc)
  line((1.56, 3.27), (2.15, 2.45), stroke: 0.9pt + ink)

  box-node(draw, (0.30, 1.65), (1.85, 2.45), tiny[k 桶 0], fill-c: okc.lighten(90%), stroke-c: okc)
  box-node(draw, (2.00, 1.65), (3.75, 2.45), tiny[本机 001], fill-c: white, stroke-c: ink)

  box-node(draw, (0.30, 0.30), (8.30, 1.40),
    [#tiny[对称度量 $d(x, y) = x xor y = d(y, x)$]\ #tiny[入站报文顺带刷新对端路由]],
    fill-c: white, stroke-c: accent)

  rect((9.1, 0.0), (17.5, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((13.30, 6.35), small[长寿优先替换与并发渐近查询])

  box-node(draw, (9.45, 4.35), (17.15, 5.80),
    [#tiny[队首保留老节点：桶满先探活老节点]\ #tiny[在线则拒收新客，抵御扰动与女巫冲刷]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  box-node(draw, (9.45, 2.25), (12.15, 3.55),
    [#tiny[查询源]\ #tiny[并发 $alpha = 3$]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  for (yy, lbl) in ((3.55, "近邻候选 1"), (2.80, "近邻候选 2"), (2.05, "近邻候选 3")) {
    box-node(draw, (13.65, yy - 0.33), (17.10, yy + 0.33), tiny[#lbl], fill-c: white)
    line((12.15, 2.90), (13.65, yy), stroke: 0.85pt + accent, mark: arrow(accent))
  }

  box-node(draw, (9.45, 0.30), (17.15, 1.45),
    [#tiny[每轮并发询问 $alpha$ 个异或更近节点]\ #tiny[渐近收敛目标并规避单点超时]],
    fill-c: okc.lighten(90%), stroke-c: okc)
})
