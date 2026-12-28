// 3.5.3 PCIe 串行树形拓扑、三层包协议栈与信用流控及 CXL / NVLink 芯片间互连图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 串行时钟恢复、PCIe 树拓扑与三层协议栈 (0 .. 7.35)
  rect((0, 0.10), (7.35, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.67, 6.22), anchor: "center", [*PCIe 点对点树拓扑与三层协议栈*])

  // 左上 树形拓扑 (0.20 .. 3.48)
  unit(draw, (0.20, 4.82), (3.48, 5.88),
    [*CPU 与根复合体 RC*\ #tiny[集成主桥与 `IOMMU`]], new: true)

  line((1.02, 4.82), (1.02, 4.32), stroke: 0.85pt + accent, mark: arrow(accent))
  line((2.70, 4.82), (2.70, 3.60), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.20, 3.30), (1.84, 4.32),
    [*GPU 端点*\ #tiny[`x16` 直连]], bg: okcol.lighten(90%), c: okcol)

  unit(draw, (1.94, 2.58), (3.48, 3.60),
    [*交换开关*\ #tiny[包路由扇出]], bg: white, c: ink)

  line((2.40, 2.58), (1.20, 2.22), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.95, 2.58), (2.95, 2.22), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.20, 1.24), (1.84, 2.22),
    [*NVMe 盘*\ #tiny[`x4` 端点]], bg: white, c: ink)
  unit(draw, (1.94, 1.24), (3.48, 2.22),
    [*高速网卡*\ #tiny[`x8` 端点]], bg: white, c: ink)

  // 左中 三层协议栈 (3.64 .. 7.14, 宽 3.50)
  unit(draw, (3.64, 4.46), (7.14, 5.88),
    [*事务层 TLP 与流控*\ #tiny[投递写免回执，读待 `CplD`\ 预通告接收缓冲信用防溢出]],
    bg: warn.lighten(92%), c: warn)

  line((5.39, 4.46), (5.39, 4.12), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (3.64, 2.84), (7.14, 4.12),
    [*数据链路层 DLLP*\ #tiny[包序号与 `32` 位 `LCRC`\ 重传缓冲配 `ACK`/`NAK`]],
    new: true)

  line((5.39, 2.84), (5.39, 2.50), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (3.64, 1.24), (7.14, 2.50),
    [*物理层 SerDes 通道*\ #tiny[差分嵌时钟消多线偏斜\ `Gen5` `x16` 达 `63 GB/s`]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.20, 0.24), (7.14, 1.08),
    tiny[并行宽总线在吉赫兹高频受多线偏斜锁死；高速串行逐对\ 独立恢复随路时钟，并按 `x1` 至 `x16` 通道弹性聚合带宽],
    bg: white, c: ink.lighten(25%))

  // 右栏 CXL 缓存一致性互连与 NVLink/NVSwitch 多卡高带宽互连 (7.62 .. 14.20)
  rect((7.62, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.91, 6.22), anchor: "center", [*CXL 一致性协议与高带宽加速器直连*])

  // 右上 CXL 三子协议复用 PCIe 物理层 (7.84 .. 13.98, 3.38 .. 5.90)
  rect((7.84, 3.38), (13.98, 5.90), radius: 0.10, fill: white, stroke: 0.85pt + accent)
  content((10.91, 5.64), anchor: "center", small(text(fill: accent)[*CXL 复用 PCIe 物理层的三路子协议*]))

  unit(draw, (8.00, 4.30), (9.88, 5.40),
    [*`CXL.io`*\ #tiny[枚举配置\ 与常规 DMA]], bg: white, c: ink)
  unit(draw, (9.97, 4.30), (11.85, 5.40),
    [*`CXL.cache`*\ #tiny[设备一致窥探\ 主机缓存行]], new: true)
  unit(draw, (11.94, 4.30), (13.82, 5.40),
    [*`CXL.mem`*\ #tiny[主机指令直访\ 扩展内存池]], bg: okcol.lighten(90%), c: okcol)

  unit(draw, (8.00, 3.50), (13.82, 4.18),
    tiny[把百纳秒级缓存行一致性与内存池扩展\ 嫁接于标准 `PCIe` 高速串行物理层之上],
    bg: accent.lighten(92%), c: accent)

  // 右下 NVLink + NVSwitch 全双工无阻塞加速器互连 (7.84 .. 13.98, 0.24 .. 3.22)
  rect((7.84, 0.24), (13.98, 3.22), radius: 0.10, fill: white, stroke: 0.85pt + warn)
  content((10.91, 2.98), anchor: "center", small(text(fill: warn)[*NVLink 与 NVSwitch 多卡高带宽直连网*]))

  for (i, gx) in ((0, 8.00), (1, 9.50), (2, 11.00), (3, 12.50)) {
    unit(draw, (gx, 1.94), (gx + 1.32, 2.74),
      [*GPU #i*\ #tiny[HBM 显存]], bg: okcol.lighten(90%), c: okcol)
    line((gx + 0.66, 1.94), (gx + 0.66, 1.54), stroke: 0.85pt + warn, mark: arrow(warn))
    line((gx + 0.44, 1.54), (gx + 0.44, 1.94), stroke: 0.85pt + warn, mark: arrow(warn))
  }

  unit(draw, (8.00, 0.36), (13.82, 1.54),
    [*NVSwitch 全对全无阻塞交叉交换网*\ #tiny[突破树形瓶颈，单卡双向 `900 GB/s` 至 `1.8 TB/s`\ 高带宽直连支撑多卡张量并行与集合通信]],
    bg: warn.lighten(92%), c: warn)
})
