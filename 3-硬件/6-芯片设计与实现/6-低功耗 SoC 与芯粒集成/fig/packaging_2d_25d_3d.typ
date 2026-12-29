#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Column 1: 2D Organic Substrate
  rect((0, 0), (5.5, 7.5), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((2.75, 7.10), anchor: "center", [2D 有机基板封装])

  box_node(draw, (0.35, 4.15), (2.65, 5.75),
    tiny[计算芯粒], bg: accent.lighten(90%), c: accent)
  box_node(draw, (2.85, 4.15), (5.15, 5.75),
    tiny[I/O 芯粒], bg: okcol.lighten(90%), c: okcol)
  for bx in (0.9, 1.8, 2.4, 3.2, 4.0, 4.7) {
    circle((bx, 3.98), radius: 0.10, fill: ink.lighten(30%), stroke: none)
  }
  box_node(draw, (0.35, 2.75), (5.15, 3.80),
    tiny[高密度有机封装基板], bg: white, c: ink)

  box_node(draw, (0.35, 0.35), (5.15, 2.25),
    tiny[凸块间距 110~130 um\ 能耗 0.50~1.0 pJ/bit\ 低成本多核拼装],
    bg: white, c: ink.lighten(25%))

  // Column 2: 2.5D CoWoS Silicon Interposer
  rect((5.85, 0), (11.55, 7.5), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((8.70, 7.10), anchor: "center", [2.5D 硅中介层（CoWoS）])

  box_node(draw, (6.20, 4.55), (8.60, 6.20),
    tiny[计算大芯粒], bg: accent.lighten(90%), c: accent)
  box_node(draw, (8.80, 4.55), (11.20, 6.20),
    tiny[HBM 堆栈\ DRAM + TSV], bg: warm.lighten(88%), c: warm)
  for bx in (6.6, 7.2, 7.8, 8.4, 9.1, 9.7, 10.3, 10.9) {
    circle((bx, 4.41), radius: 0.07, fill: accent, stroke: none)
  }
  box_node(draw, (6.20, 3.55), (11.20, 4.28),
    tiny[亚微米 RDL 无源硅中介层], bg: accent.lighten(86%), c: accent)
  box_node(draw, (6.20, 2.65), (11.20, 3.35),
    tiny[有机封装基板], bg: white, c: ink)

  box_node(draw, (6.20, 0.35), (11.20, 2.25),
    tiny[微凸块间距 25~55 um\ 能耗 0.25~0.50 pJ/bit\ 千位宽超宽近存互连],
    bg: white, c: accent)

  // Column 3: 3D Cu-Cu Hybrid Bonding
  rect((11.9, 0), (17.6, 7.5), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((14.75, 7.10), anchor: "center", [3D 铜对铜混合键合])

  box_node(draw, (12.25, 5.95), (17.25, 6.60),
    tiny[顶部集成散热盖 IHS], bg: ink.lighten(85%), c: ink)
  box_node(draw, (12.25, 4.95), (17.25, 5.82),
    tiny[上层计算芯粒（110 W 置顶）], bg: bad.lighten(88%), c: bad)
  box_node(draw, (12.25, 4.10), (17.25, 4.82),
    tiny[无凸块 Cu-Cu 混合键合（9 um）], bg: warm.lighten(84%), c: warm)
  box_node(draw, (12.25, 3.10), (17.25, 3.98),
    tiny[下层缓存芯粒（15 W + TSV）], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (12.25, 2.40), (17.25, 2.98),
    tiny[底部中介层与基板], bg: white, c: ink)

  box_node(draw, (12.25, 0.35), (17.25, 2.25),
    tiny[逾万根/mm²，0.04 pJ/bit\ 发热核贴散热盖峰值 59.0 ℃\ （比置底方案降温 16.1 ℃）],
    bg: okcol.lighten(91%), c: okcol)
})
