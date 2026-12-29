// 3.4.2 图6：贪心垃圾回收有效页搬移闭环与写放大系数 WAF 定量推导。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：贪心垃圾回收闭环 (0 .. 9.65)
  rect((0, 0), (9.65, 6.35), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((4.82, 5.95), anchor: "center", [贪心垃圾回收有效页搬移与整块擦除])

  // 待回收脏块 B0
  rect((0.35, 1.85), (4.35, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + bad)
  content((2.35, 5.12), anchor: "center", tiny(text(fill: bad)[脏块 B0（有效页 $v$）]))
  box_node(draw, (0.60, 4.22), (4.10, 4.78), tiny[失效页], bg: grey, c: ink.lighten(40%))
  box_node(draw, (0.60, 3.46), (4.10, 4.02), tiny[失效页], bg: grey, c: ink.lighten(40%))
  box_node(draw, (0.60, 2.70), (4.10, 3.26), tiny[残存有效页 $v$], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (0.60, 1.98), (4.10, 2.52), tiny[TRIM 失效页], bg: grey, c: ink.lighten(40%))

  // 周转空闲块 B2
  rect((5.35, 1.85), (9.30, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((7.32, 5.12), anchor: "center", tiny(text(fill: accent)[空闲块 B2（共 $P$ 页）]))
  box_node(draw, (5.60, 4.22), (9.05, 4.78), tiny[1. 抄入有效页 $v$], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (5.60, 3.46), (9.05, 4.02), tiny[主机新写页], bg: accent.lighten(90%), c: accent)
  box_node(draw, (5.60, 2.70), (9.05, 3.26), tiny[净腾出空闲页], bg: white, c: ink.lighten(45%))
  box_node(draw, (5.60, 1.98), (9.05, 2.52), tiny[净腾出空闲页], bg: white, c: ink.lighten(45%))

  // 有效页搬移箭头
  line((4.12, 2.98), (5.58, 4.50), stroke: 1.0pt + okcol, mark: arrow(okcol))

  box_node(draw, (0.35, 0.30), (9.30, 1.55),
    tiny[2. 刷新映射表后整块擦除 B0 \ 净释放 $(P - v)$ 个可用空闲页],
    bg: white, c: bad)

  // 右栏：写放大系数推导 (10.05 .. 17.15)
  rect((10.05, 0), (17.15, 6.35), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((13.60, 5.95), anchor: "center", [写放大系数 WAF 推导])

  box_node(draw, (10.35, 3.85), (16.85, 5.45),
    small[$"WAF" = ("主机写" + "搬移写") / "主机写" approx P / (P - v)$],
    bg: white, c: accent, w: 0.85pt)

  box_node(draw, (10.35, 2.15), (16.85, 3.58),
    tiny[顺序覆写（$v = 0$）：$"WAF" = 1.0$ \ 半块搬移（$v = 0.5 P$）：$"WAF" = 2.0$],
    bg: bad.lighten(92%), c: bad)

  box_node(draw, (10.35, 0.30), (16.85, 1.88),
    tiny[预留空间 OP（7%~28%）与 TRIM \ 压低有效页 $v$，延长擦写寿命],
    bg: okcol.lighten(90%), c: okcol)
})
