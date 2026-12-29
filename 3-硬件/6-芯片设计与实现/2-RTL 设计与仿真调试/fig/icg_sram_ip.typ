#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.15), (8.35, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((4.17, 7.92), anchor: "center", [工艺单元封装：门控时钟与存储])

  boxnode(draw, (0.35, 6.00), (8.00, 7.45),
    [禁手写 `gclk = clk & en`\ #tiny[高电平毛刺直穿成伪时钟沿]],
    bg: bad.lighten(92%), c: bad)

  rect((0.35, 2.85), (8.00, 5.65), radius: 0.12, fill: white, stroke: 0.85pt + okcol)
  content((4.17, 5.30), anchor: "center", small(text(fill: okcol)[标准门控时钟 `icg_wrapper`]))

  boxnode(draw, (0.60, 3.15), (2.75, 4.90),
    [测试或门\ #tiny[`en|test_en`]],
    bg: grey.lighten(40%), c: ink)
  boxnode(draw, (3.10, 3.15), (5.35, 4.90),
    [低通锁存\ #tiny[`clk` 高闭锁]],
    bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (5.70, 3.15), (7.75, 4.90),
    [时钟与门\ #tiny[纯净 `gclk`]],
    bg: accent.lighten(90%), c: accent)

  line((2.75, 4.02), (3.10, 4.02), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.35, 4.02), (5.70, 4.02), stroke: 0.8pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.35, 0.50), (8.00, 2.45),
    [存储包装层 `sram_wrapper`\ #small[仿真切数组，流片切 6T 硬宏]],
    bg: accent.lighten(90%), c: accent)

  rect((8.85, 0.15), (17.20, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((13.02, 7.92), anchor: "center", [软硬核模块标准总线集成])

  boxnode(draw, (9.20, 5.95), (12.80, 7.45),
    [可综合软核\ #tiny[处理器与 DMA]],
    bg: accent.lighten(90%), c: accent)
  boxnode(draw, (13.25, 5.95), (16.85, 7.45),
    [自研加速器\ #tiny[脉动阵与缓存]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (9.20, 4.15), (16.85, 5.35),
    [AXI4 互连矩阵与 APB 配置桥],
    bg: white, c: accent, w: 0.9pt)

  line((11.00, 5.95), (11.00, 5.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((15.05, 5.95), (15.05, 5.35), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (9.20, 2.20), (11.55, 3.55),
    [锁相环\ #tiny[PLL 硬核]],
    bg: bad.lighten(92%), c: bad)
  boxnode(draw, (11.85, 2.20), (14.20, 3.55),
    [高速串行\ #tiny[SerDes]],
    bg: bad.lighten(92%), c: bad)
  boxnode(draw, (14.50, 2.20), (16.85, 3.55),
    [内存接口\ #tiny[DDR PHY]],
    bg: bad.lighten(92%), c: bad)

  line((10.37, 4.15), (10.37, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))
  line((13.02, 4.15), (13.02, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))
  line((15.67, 4.15), (15.67, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))

  boxnode(draw, (9.20, 0.50), (16.85, 1.85),
    [模拟电源与差分线直连顶层焊盘环],
    bg: okcol.lighten(90%), c: okcol)
})
