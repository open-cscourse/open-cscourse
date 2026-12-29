// Folded call-stack Flame Graph width encoding and flat-top hotspot reading.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.10), (16.30, 7.00), radius: 0.14, fill: white, stroke: 0.75pt + ink.lighten(35%))

  box_node(draw, (0.40, 1.15), (10.40, 2.00), tiny[`main`（100% 样本）], bg: panel, c: ink, r: 0.08)

  box_node(draw, (0.40, 2.10), (1.40, 2.95), tiny[`io`], bg: accent.lighten(92%), c: accent, r: 0.08)
  box_node(draw, (1.45, 2.10), (10.40, 2.95), tiny[`train_step`（90% 样本）], bg: accent.lighten(88%), c: accent, r: 0.08)

  box_node(draw, (1.45, 3.05), (3.40, 3.90), tiny[`clip`], bg: accent.lighten(92%), c: accent, r: 0.08)
  box_node(draw, (3.45, 3.05), (5.40, 3.90), tiny[`decode`], bg: accent.lighten(92%), c: accent, r: 0.08)
  box_node(draw, (5.45, 3.05), (10.40, 3.90), tiny[`gemm_pack`（50% 宽平顶）], bg: bad.lighten(84%), c: bad, w: 1.0pt, r: 0.08)

  box_node(draw, (1.45, 4.00), (3.40, 4.85), tiny[`norm`], bg: white, c: ink.lighten(25%), r: 0.08)
  box_node(draw, (3.45, 4.00), (5.40, 4.85), tiny[`memcpy`], bg: white, c: ink.lighten(25%), r: 0.08)

  box_node(draw, (5.20, 5.45), (10.65, 6.55),
    tiny(text(fill: bad)[无子函数遮盖的顶层宽平顶\ 代表正在栈顶消耗周期的自身热点]),
    bg: bad.lighten(93%), c: bad)
  line((7.92, 5.45), (7.92, 3.95), stroke: 0.9pt + bad, mark: arrow(bad))

  line((0.40, 0.78), (10.40, 0.78), stroke: 0.8pt + ink, mark: biarrow(ink))
  content((5.40, 0.42), anchor: "center", tiny[按字母序归并相同前缀调用栈，框宽编码采样占比而非时间顺序])

  box_node(draw, (11.15, 3.80), (15.85, 5.65),
    tiny[底层宽框\ 含全部子孙耗时\ 非自身计算瓶颈],
    bg: panel, c: ink)

  box_node(draw, (11.15, 1.40), (15.85, 3.25),
    tiny(text(fill: accent)[纵轴表示调用深度\ 父函数托举子函数\ 平顶宽度决定优先级]),
    bg: accent.lighten(92%), c: accent)
})
