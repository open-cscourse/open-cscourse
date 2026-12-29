// FPGA 4-LUT + switch box fabric and multi-FPGA TDM partitioning
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: FPGA LUT slice & switch box routing
  rect((0, 0), (9.35, 7.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.68, 7.38), anchor: "center", small[*岛式 FPGA 布线矩阵与 4-LUT 逻辑片*])

  // Island array & Switch Box (SB)
  rect((0.30, 4.30), (9.05, 6.95), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((4.68, 6.62), anchor: "center", tiny(text(fill: accent)[*可编程互连占 70% 至 80% 硅面积*]))

  let tiles = (([CLB], accent), ([BRAM], okcol), ([CLB], accent), ([DSP], warm))
  for i in range(4) {
    let xl = 0.55 + i * 2.15
    let (nm, col) = tiles.at(i)
    boxnode(draw, (xl, 5.55), (xl + 1.50, 6.28), tiny[*#nm*], bg: col.lighten(88%), c: col)
    boxnode(draw, (xl, 4.48), (xl + 1.50, 5.20), tiny[*#nm*], bg: col.lighten(88%), c: col)
  }
  for i in range(3) {
    let sx = 2.13 + i * 2.15
    line((sx + 0.20, 4.42), (sx + 0.20, 6.34), stroke: 0.65pt + ink.lighten(30%))
    boxnode(draw, (sx, 5.22), (sx + 0.42, 5.52), tiny[SB], bg: bad.lighten(85%), c: bad, r: 0.05)
  }
  line((0.48, 5.37), (8.88, 5.37), stroke: 0.65pt + ink.lighten(30%))

  // 4-LUT Slice internal datapath
  rect((0.30, 0.30), (9.05, 4.00), radius: 0.10, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.68, 3.65), anchor: "center", tiny(text(fill: accent)[*CLB 逻辑片内部查表通路*]))

  boxnode(draw, (0.55, 1.35), (2.85, 3.20),
    tiny[*16 位配置*\ *SRAM*\ 真值表掩码], bg: bad.lighten(91%), c: bad)

  boxnode(draw, (3.25, 1.35), (5.65, 3.20),
    tiny[*16:1 多路树*\ *(4-LUT)*\ 四输入选通], bg: white, c: accent)
  line((2.85, 2.28), (3.25, 2.28), stroke: 0.85pt + bad, mark: arrow(bad))

  line((4.45, 0.68), (4.45, 1.35), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.45, 0.48), anchor: "center", tiny[输入 a, b, c, d])

  boxnode(draw, (6.05, 2.38), (8.85, 3.28),
    tiny[*专用进位链*], bg: warm.lighten(90%), c: warm)

  boxnode(draw, (6.05, 1.12), (8.85, 2.15),
    tiny[*触发器 DFF*\ 带使能端 CE], bg: okcol.lighten(90%), c: okcol)

  line((5.65, 2.75), (6.05, 2.83), stroke: 0.8pt + warm, mark: arrow(warm))
  line((5.65, 1.75), (6.05, 1.64), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // Right panel: Multi-FPGA ASIC prototyping & TDM pin multiplexing
  rect((9.75, 0), (17.20, 7.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.48, 7.38), anchor: "center", small[*超大芯片跨片分割与时分复用*])

  boxnode(draw, (10.15, 5.25), (16.80, 6.85),
    small[*FPGA A（处理器核簇）*\ 门控时钟转 CE，多口堆入 BRAM],
    bg: white, c: accent, w: 0.85pt)

  boxnode(draw, (10.15, 2.65), (16.80, 4.45),
    small[*16:1 时分复用桥（TDM）*\ 千根片内线并串复用板级引脚\ 原型主频限至 10 至 25 MHz],
    bg: warm.lighten(91%), c: warm, w: 0.85pt)

  boxnode(draw, (10.15, 0.40), (16.80, 1.85),
    small[*FPGA B（访存与外设）*\ 嵌逻辑分析仪 ILA 触发采样],
    bg: white, c: okcol, w: 0.85pt)

  line((13.48, 5.25), (13.48, 4.45), stroke: 0.9pt + accent, mark: arrow(accent))
  line((13.48, 2.65), (13.48, 1.85), stroke: 0.9pt + warm, mark: arrow(warm))
})
