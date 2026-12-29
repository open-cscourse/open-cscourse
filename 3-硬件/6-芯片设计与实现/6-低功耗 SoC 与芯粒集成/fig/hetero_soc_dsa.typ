#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Heterogeneous SoC interconnect
  rect((0, 0), (8.9, 7.6), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.45, 7.20), anchor: "center", [异构 SoC 集群与分级互连])

  box_node(draw, (0.3, 5.25), (2.9, 6.75),
    tiny[乱序大核簇\ 前台突发线程], bg: bad.lighten(90%), c: bad)
  box_node(draw, (3.15, 5.25), (5.75, 6.75),
    tiny[高能效小核簇\ 后台常驻服务], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (6.0, 5.25), (8.6, 6.75),
    tiny[加速器 DSA\ 脉动阵列], bg: accent.lighten(90%), c: accent)

  for cx in (1.6, 4.45, 7.3) {
    line((cx, 5.25), (cx, 4.65), stroke: 0.8pt + accent, mark: arrow(accent))
  }

  box_node(draw, (0.3, 3.70), (8.6, 4.62),
    tiny[AMBA CHI 一致性互连（监听过滤）], bg: accent.lighten(86%), c: accent)

  line((0.85, 3.70), (0.85, 1.72), stroke: 0.9pt + accent, mark: arrow(accent))

  box_node(draw, (1.45, 2.25), (4.65, 3.30),
    tiny[ISP / 编解码], bg: white, c: ink)
  box_node(draw, (5.20, 2.25), (8.60, 3.30),
    tiny[非一致性 AXI / NoC], bg: warm.lighten(90%), c: warm)
  line((4.65, 2.77), (5.20, 2.77), stroke: 0.8pt + warm, mark: arrow(warm))
  line((6.90, 2.25), (6.90, 1.72), stroke: 0.9pt + warm, mark: arrow(warm))

  box_node(draw, (0.3, 0.30), (8.6, 1.70),
    small[共享系统级缓存 SLC 与 LPDDR 控制\ #tiny[削减高能耗片外 DRAM 访存]],
    bg: white, c: ink)

  // Right panel: Energy breakdown per MAC
  rect((9.3, 0), (17.6, 7.6), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.45, 7.20), anchor: "center", [单次乘加能量账本对比])

  rect((9.6, 4.35), (17.3, 6.75), radius: 0.12, fill: white, stroke: 0.8pt + bad)
  content((13.45, 6.35), anchor: "center", tiny(text(fill: bad)[通用乱序核 92.0 pJ（10.87 GOPS/W）]))
  rect((9.9, 5.15), (14.6, 5.90), fill: bad.lighten(80%), stroke: 0.65pt + bad)
  content((12.25, 5.52), anchor: "center", tiny[控制 64.0 pJ])
  rect((14.6, 5.15), (16.75, 5.90), fill: warm.lighten(82%), stroke: 0.65pt + warm)
  content((15.67, 5.52), anchor: "center", tiny[缓存 27.2])
  rect((16.75, 5.15), (17.0, 5.90), fill: okcol, stroke: 0.65pt + okcol)
  content((13.45, 4.72), anchor: "center", tiny[纯算术 0.8 pJ（占 0.87%）])

  rect((9.6, 1.95), (17.3, 4.05), radius: 0.12, fill: white, stroke: 0.8pt + okcol)
  content((13.45, 3.68), anchor: "center", tiny(text(fill: okcol)[专用加速器 DSA 2.3 pJ（434.78 GOPS/W）]))
  rect((9.9, 2.65), (11.2, 3.35), fill: bad.lighten(82%), stroke: 0.65pt + bad)
  content((10.55, 3.00), anchor: "center", tiny[0.45])
  rect((11.2, 2.65), (14.1, 3.35), fill: accent.lighten(84%), stroke: 0.65pt + accent)
  content((12.65, 3.00), anchor: "center", tiny[暂存器 1.05 pJ])
  rect((14.1, 2.65), (16.6, 3.35), fill: okcol.lighten(78%), stroke: 0.65pt + okcol)
  content((15.35, 3.00), anchor: "center", tiny[算术 0.8 pJ])
  content((13.45, 2.28), anchor: "center", tiny[阵列共享译码，算术升至 34.8%])

  box_node(draw, (9.6, 0.30), (17.3, 1.65),
    small[每瓦算力提升 40.0 倍\ #tiny[脉动直连消除逾 95% 控制搬运开销]],
    bg: okcol.lighten(91%), c: okcol)
})
