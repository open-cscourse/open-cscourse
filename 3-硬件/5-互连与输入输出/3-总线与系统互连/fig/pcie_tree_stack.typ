#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：PCIe 点对点树形拓扑（0 .. 8.1）
  rect((0, 0), (8.1, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.05, 7.18), anchor: "center", [*PCIe 点对点树形拓扑*])

  boxnode(draw, (1.85, 5.70), (6.25, 6.75),
    [CPU 核心簇与主存], bg: white, c: ink)
  line((4.05, 5.70), (4.05, 5.20), stroke: 0.9pt + ink, mark: barrow(ink))

  boxnode(draw, (1.35, 3.95), (6.75, 5.20),
    [根复合体 `Root Complex`\ #tiny[主机桥与 `IOMMU`]], bg: accent.lighten(90%), c: accent)

  line((2.45, 3.95), (1.85, 3.10), stroke: 0.9pt + okcol, mark: barrow(okcol))
  content((1.35, 3.55), anchor: "center", tiny(text(fill: okcol)[`x16`]))

  line((5.55, 3.95), (5.55, 3.10), stroke: 0.9pt + accent, mark: barrow(accent))
  content((6.10, 3.55), anchor: "center", tiny(text(fill: accent)[`x16`]))

  boxnode(draw, (0.35, 1.90), (3.35, 3.10),
    [GPU 端点\ #tiny[`Endpoint`]], bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (3.85, 1.90), (7.70, 3.10),
    [交换开关 `Switch`\ #tiny[地址与 ID 路由]], bg: white, c: accent)

  line((4.80, 1.90), (4.60, 1.35), stroke: 0.8pt + ink, mark: barrow(ink))
  line((6.75, 1.90), (6.85, 1.35), stroke: 0.8pt + ink, mark: barrow(ink))

  boxnode(draw, (3.55, 0.30), (5.60, 1.35),
    [NVMe 盘\ #tiny[`x4`]], bg: white, c: ink)
  boxnode(draw, (5.80, 0.30), (7.80, 1.35),
    [高速网卡\ #tiny[`x8`]], bg: white, c: ink)

  boxnode(draw, (0.35, 0.30), (3.35, 1.35),
    tiny[独立全双工链路\ 无共享电气争用], bg: white, c: ink.lighten(30%))

  // 右栏：三层数据包协议栈（8.6 .. 17.5）
  rect((8.6, 0), (17.5, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.05, 7.18), anchor: "center", [*PCIe 三层数据包协议栈*])

  rect((8.95, 4.95), (17.15, 6.70), radius: 0.12, fill: white, stroke: 0.8pt + bad)
  content((13.05, 6.38), anchor: "center", small(text(fill: bad)[*1. 事务层（TLP 分组）*]))
  boxnode(draw, (9.35, 5.18), (12.15, 6.02), tiny[TLP 包头\ 12 至 16 B], bg: bad.lighten(92%), c: bad)
  boxnode(draw, (12.25, 5.18), (16.75, 6.02), tiny[数据净荷（0 至 4096 B）], bg: accent.lighten(90%), c: accent)

  line((13.05, 4.95), (13.05, 4.52), stroke: 0.85pt + ink, mark: arrow(ink))

  rect((8.95, 2.65), (17.15, 4.52), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((13.05, 4.20), anchor: "center", small(text(fill: accent)[*2. 数据链路层（检错重传）*]))
  boxnode(draw, (9.20, 2.90), (10.95, 3.82), tiny[序号\ 2 B], bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (11.05, 2.90), (15.00, 3.82), tiny[上层完整 TLP], bg: grey, c: ink)
  boxnode(draw, (15.10, 2.90), (16.90, 3.82), tiny[`LCRC`\ 4 B], bg: okcol.lighten(90%), c: okcol)

  line((13.05, 2.65), (13.05, 2.22), stroke: 0.85pt + ink, mark: arrow(ink))

  rect((8.95, 0.30), (17.15, 2.22), radius: 0.12, fill: white, stroke: 0.8pt + okcol)
  content((13.05, 1.90), anchor: "center", small(text(fill: okcol)[*3. 物理层（编码与条带化）*]))
  boxnode(draw, (9.20, 0.55), (10.75, 1.52), tiny[帧头], bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (10.85, 0.55), (15.25, 1.52), tiny[128b/130b 或 PAM4\ 多通道字节条带], bg: accent.lighten(92%), c: accent)
  boxnode(draw, (15.35, 0.55), (16.90, 1.52), tiny[帧尾], bg: okcol.lighten(90%), c: okcol)
})
