#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (8.3, 5.4), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.8pt + okcol)
  content((4.15, 4.95), anchor: "center", [分层缓存、紧凑布局与异步预取])

  unit(draw, (0.4, 3.2), (7.9, 4.45),
    tiny[记忆化查表与连续紧凑数组\ #micro[免去重复重算，收缩工作集稳驻缓存]],
    bg: white, c: okcol, w: 0.8pt)

  content((0.4, 2.65), anchor: "west", micro[时间流水重叠：])
  unit(draw, (0.4, 1.55), (4.0, 2.35), micro[计算第 k 分块], bg: accent.lighten(88%), c: accent, w: 0.75pt)
  unit(draw, (4.1, 1.55), (7.9, 2.35), micro[计算第 k+1 分块], bg: accent.lighten(88%), c: accent, w: 0.75pt)
  unit(draw, (0.6, 0.55), (6.2, 1.35), micro[异步预取第 k+1 块掩盖延迟], bg: gold.lighten(88%), c: gold, w: 0.75pt)
  line((4.1, 1.35), (4.5, 1.55), stroke: 0.8pt + gold, mark: arrow(gold))

  rect((8.9, 0.2), (17.2, 5.4), radius: 0.14, fill: purple.lighten(95%), stroke: 0.8pt + purple)
  content((13.05, 4.95), anchor: "center", [批处理摊销固定启动开销])

  content((9.3, 4.15), anchor: "west", tiny[逐笔调用（$B = 1$）：每次均付固定开销 $T_0$])
  unit(draw, (9.3, 3.2), (12.2, 3.85), micro[启动 $T_0$], bg: bad.lighten(75%), c: bad, w: 0.75pt)
  rect((12.2, 3.2), (12.75, 3.85), fill: okcol.lighten(60%), stroke: 0.7pt + okcol)
  unit(draw, (13.1, 3.2), (16.0, 3.85), micro[启动 $T_0$], bg: bad.lighten(75%), c: bad, w: 0.75pt)
  rect((16.0, 3.2), (16.55, 3.85), fill: okcol.lighten(60%), stroke: 0.7pt + okcol)

  content((9.3, 2.6), anchor: "west", tiny[聚批调用（$B >= 9 B_(1\/2)$）：均摊开销降至 $T_0 \/ B$])
  unit(draw, (9.3, 1.65), (11.5, 2.3), micro[单次 $T_0$], bg: bad.lighten(75%), c: bad, w: 0.75pt)
  unit(draw, (11.5, 1.65), (16.8, 2.3), micro[连续有效计算（达九成峰值）], bg: okcol.lighten(85%), c: okcol, w: 0.8pt)

  unit(draw, (9.2, 0.55), (16.9, 1.35),
    micro[半峰值点 $B_(1\/2) = T_0 \/ t_("item")$，受尾延迟时间窗约束],
    bg: white, c: purple, w: 0.75pt)
})
