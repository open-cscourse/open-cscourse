#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：共享并行总线（0 .. 8.3）
  rect((0, 0), (8.3, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.15, 7.18), anchor: "center", [*共享并行宽总线（百兆赫兹瓶颈）*])

  boxnode(draw, (0.35, 5.55), (2.65, 6.65), [主控 A\ #tiny[驱动信号]], bg: white, c: ink)
  boxnode(draw, (3.00, 5.55), (5.30, 6.65), [主控 B\ #tiny[共享争用]], bg: white, c: ink)
  boxnode(draw, (5.65, 5.55), (7.95, 6.65), [从设备群\ #tiny[容性负载]], bg: white, c: ink)

  for (idx, dy, sk) in ((0, 4.70, 0.0), (1, 4.25, 0.45), (2, 3.80, 0.95), (3, 3.35, 0.25)) {
    line((0.45, dy), (7.85, dy), stroke: 0.85pt + bad.lighten(20%))
    rect((2.30 + sk, dy - 0.13), (4.10 + sk, dy + 0.13), fill: bad.lighten(82%), stroke: 0.6pt + bad)
  }
  line((1.50, 5.55), (1.50, 4.70), stroke: 0.7pt + ink)
  line((4.15, 5.55), (4.15, 4.70), stroke: 0.7pt + ink)
  line((6.80, 5.55), (6.80, 4.70), stroke: 0.7pt + ink)

  line((4.10, 3.12), (4.10, 5.00), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))
  line((5.05, 3.12), (5.05, 5.00), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))
  content((6.45, 4.98), anchor: "center", tiny(text(fill: bad)[偏斜 $t_"skew"$]))

  boxnode(draw, (0.35, 1.65), (7.95, 2.85),
    [全局时钟线 + 32/64 位并行线\ #tiny[$T_"clk" > t_"clk-q" + t_"prop" + t_"setup" + t_"skew"$]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (0.35, 0.30), (7.95, 1.35),
    small[多线偏斜与反射吞噬采样窗口], bg: white, c: bad)

  // 右栏：高速串行差分点对点链路（8.9 .. 17.5）
  rect((8.9, 0), (17.5, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.2, 7.18), anchor: "center", [*高速串行点对点链路（数十 GT/s）*])

  boxnode(draw, (9.25, 4.55), (11.55, 6.55),
    [发送端\ `Tx SerDes`\ #tiny[并串转换\ 线路编码]], bg: accent.lighten(90%), c: accent)

  boxnode(draw, (14.85, 4.55), (17.15, 6.55),
    [接收端\ `Rx CDR`\ #tiny[提随路时钟\ 弹性对齐]], bg: okcol.lighten(90%), c: okcol)

  line((11.55, 6.00), (14.85, 6.00), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.55, 5.72), (14.85, 5.72), stroke: 0.9pt + accent, mark: arrow(accent))
  content((13.20, 6.32), anchor: "center", tiny(text(fill: accent)[差分对 `Lane 0`（`D+` / `D-`）]))

  line((11.55, 5.05), (14.85, 5.05), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((11.55, 4.77), (14.85, 4.77), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((13.20, 4.42), anchor: "center", tiny(text(fill: okcol)[差分对 `Lane N`（嵌时钟）]))

  boxnode(draw, (9.25, 1.65), (17.15, 3.85),
    [逐通道自恢复随路采样时钟\ #tiny[低压差分抑噪，点对点独占匹配\ 弹性缓冲对齐 x1 至 x16 通道]],
    bg: white, c: accent)

  boxnode(draw, (9.25, 0.30), (17.15, 1.35),
    small[消除偏斜，单路达 32 至 64 GT/s], bg: okcol.lighten(92%), c: okcol)
})
