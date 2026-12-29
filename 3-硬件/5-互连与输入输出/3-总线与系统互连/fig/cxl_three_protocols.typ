#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.5, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((8.75, 7.18), anchor: "center", [*CXL 复用 PCIe 物理层统一缓存一致性内存域*])

  // 左侧：主机处理器域（0.35 .. 5.25）
  rect((0.35, 1.55), (5.25, 6.65), radius: 0.14, fill: white, stroke: 0.85pt + ink)
  content((2.80, 6.28), anchor: "center", [*CPU 主机域*])

  boxnode(draw, (0.65, 4.75), (4.95, 5.85),
    [多核与各级缓存\ #tiny[`load` / `store` 指令]], bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.65, 3.30), (4.95, 4.45),
    [一致性主桥\ #tiny[目录窥探裁决]], bg: white, c: accent)

  boxnode(draw, (0.65, 1.85), (4.95, 3.00),
    [本地 DRAM 通道], bg: okcol.lighten(90%), c: okcol)

  // 中间：复用 PCIe SerDes 的三路子协议（5.85 .. 11.65）
  rect((5.85, 1.55), (11.65, 6.65), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((8.75, 6.28), anchor: "center", small(text(fill: accent)[*动态复合三子协议*]))

  boxnode(draw, (6.20, 4.85), (11.30, 5.85),
    [`CXL.io`\ #tiny[配置枚举、中断与 DMA]], bg: grey, c: ink)
  line((5.25, 5.35), (6.20, 5.35), stroke: 0.85pt + ink, mark: barrow(ink))
  line((11.30, 5.35), (12.25, 5.35), stroke: 0.85pt + ink, mark: barrow(ink))

  boxnode(draw, (6.20, 3.55), (11.30, 4.55),
    [`CXL.cache`\ #tiny[设备窥探主机 64 B 缓存行]], bg: accent.lighten(90%), c: accent)
  line((5.25, 4.05), (6.20, 4.05), stroke: 0.85pt + accent, mark: barrow(accent))
  line((11.30, 4.05), (12.25, 4.05), stroke: 0.85pt + accent, mark: barrow(accent))

  boxnode(draw, (6.20, 2.25), (11.30, 3.25),
    [`CXL.mem`\ #tiny[主机百纳秒直访扩展内存]], bg: okcol.lighten(90%), c: okcol)
  line((5.25, 2.75), (6.20, 2.75), stroke: 0.85pt + okcol, mark: barrow(okcol))
  line((11.30, 2.75), (12.25, 2.75), stroke: 0.85pt + okcol, mark: barrow(okcol))

  content((8.75, 1.85), anchor: "center", tiny[共用 PCIe 5.0 / 6.0 SerDes 引脚])

  // 右侧：加速器与内存扩展域（12.25 .. 17.15）
  rect((12.25, 1.55), (17.15, 6.65), radius: 0.14, fill: white, stroke: 0.85pt + okcol)
  content((14.70, 6.28), anchor: "center", [*CXL 设备域*])

  boxnode(draw, (12.55, 4.35), (16.85, 5.85),
    [加速核与设备缓存\ #tiny[免刷缓存共享指针]], bg: accent.lighten(90%), c: accent)

  boxnode(draw, (12.55, 1.85), (16.85, 4.00),
    [扩展 DRAM 内存池\ #tiny[纳入统一物理地址域]], bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.35, 0.30), (17.15, 1.25),
    small[硬件维护跨芯片缓存一致性，省去传统 PCIe 显式拷贝与驱动同步开销],
    bg: white, c: accent)
})
