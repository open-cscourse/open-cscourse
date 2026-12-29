#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (7.8, 6.2), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((3.90, 5.75), title_txt[B+ 树原地页更新（读友好）])

  box_node(draw, (1.10, 4.15), (6.70, 5.20),
    [#small[内存缓冲池内部索引页]],
    bg: white, c: accent)

  box_node(draw, (0.35, 1.90), (3.75, 3.45),
    [#small[16 KiB 数据叶页]\ #tiny[改小键需刷整页]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (4.05, 1.90), (7.45, 3.45),
    [#small[防撕裂双写缓冲]\ #tiny[加预写日志保原子]],
    bg: amb.lighten(92%), c: amb)

  line((2.80, 4.15), (2.05, 3.45), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.00, 4.15), (5.75, 3.45), stroke: 0.9pt + amb, mark: arrow(amb))

  box_node(draw, (0.35, 0.35), (7.45, 1.25),
    [#tiny[点查一次寻路，随机写放大显著]],
    bg: white, c: bad, w: 0.7pt)

  rect((8.2, 0.0), (17.1, 6.2), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((12.65, 5.75), title_txt[LSM-Tree 顺序归并（写高吞吐）])

  box_node(draw, (8.55, 4.05), (12.35, 5.25),
    [#small[顺序追加 WAL]\ #tiny[崩溃恢复保障]],
    bg: amb.lighten(92%), c: amb)

  box_node(draw, (12.85, 4.05), (16.75, 5.25),
    [#small[内存表 MemTable]\ #tiny[满额冻结顺序刷盘]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (8.55, 1.85), (12.75, 3.35),
    [#small[多级不可变 SSTable]\ #tiny[L0 -> L1 -> L2 后台归并]],
    bg: okc.lighten(91%), c: okc)

  box_node(draw, (13.20, 1.85), (16.75, 3.35),
    [#small[内存布隆过滤器]\ #tiny[跳过不含键文件]],
    bg: white, c: accent)

  line((12.35, 4.65), (12.85, 4.65), stroke: 0.9pt + amb, mark: arrow(amb))
  line((14.80, 4.05), (11.50, 3.35), stroke: 1.0pt + okc, mark: arrow(okc))
  line((13.20, 2.60), (12.75, 2.60), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"), mark: arrow(accent))

  box_node(draw, (8.55, 0.35), (16.75, 1.25),
    [#tiny[随机写全转顺序流，支撑高吞吐分片]],
    bg: white, c: okc, w: 0.7pt)
})
