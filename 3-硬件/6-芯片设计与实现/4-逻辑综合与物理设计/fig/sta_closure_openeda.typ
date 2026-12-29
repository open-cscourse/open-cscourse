// Fig 7: STA DAG propagation, hold buffer closure and open-source RTL-to-GDSII stack
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: STA DAG & Hold Buffer Closure
  rect((0.2, 0.3), (9.0, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((4.6, 6.42), anchor: "center", [STA 有向无环图传播与保持违例修复])

  // Forward / Backward propagation diagram
  rect((0.55, 2.85), (8.65, 5.90), radius: 0.10, fill: white, stroke: 0.75pt + ink.lighten(35%))
  line((1.1, 5.55), (7.9, 5.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.5, 5.25), anchor: "center", tiny(text(fill: accent)[正向拓扑传播最晚到达时间 Arrival]))

  box_node(draw, (0.85, 3.85), (2.25, 4.75), tiny[`G1/G2`], bg: grey.lighten(35%), c: ink)
  line((2.25, 4.30), (3.15, 4.30), stroke: 0.8pt + ink, mark: arrow(ink))
  box_node(draw, (3.15, 3.85), (4.65, 4.75), tiny[`G3`\ -70 ps], bg: bad.lighten(88%), c: bad)
  line((4.65, 4.30), (5.55, 4.30), stroke: 0.8pt + bad, mark: arrow(bad))
  box_node(draw, (5.55, 3.85), (8.35, 4.75),
    tiny[WNS = -70 ps\ TNS = -100 ps], bg: bad.lighten(90%), c: bad)

  line((7.9, 3.20), (1.1, 3.20), stroke: (paint: warm, thickness: 0.85pt, dash: "dashed"), mark: arrow(warm))
  content((4.5, 3.50), anchor: "center", tiny(text(fill: warm)[反向逆拓扑传播最晚要求时间 Required]))

  // Hold buffer insertion box
  box_node(draw, (0.55, 0.60), (8.65, 2.55),
    small[短路径保持违例 -38 ps，插 2 颗延迟缓冲\ 保持恢复至 +6 ps，建立仍留 +344 ps],
    bg: okcol.lighten(91%), c: okcol)

  // Right panel: Open-source RTL-to-GDSII toolchain
  rect((9.4, 0.3), (16.9, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + okcol)
  content((13.15, 6.42), anchor: "center", [全开源 RTL-to-GDSII 流片栈])

  box_node(draw, (9.8, 4.95), (16.5, 5.90),
    small[Chisel / Verilog (RISC-V SoC)], bg: white, c: ink)
  line((13.15, 4.95), (13.15, 4.50), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (9.8, 3.55), (16.5, 4.50),
    small[Yosys + ABC 开源逻辑综合映射], bg: accent.lighten(91%), c: accent)
  line((13.15, 3.55), (13.15, 3.10), stroke: 0.8pt + okcol, mark: arrow(okcol))

  box_node(draw, (9.8, 2.00), (16.5, 3.10),
    small[OpenROAD 布局时钟布线与 OpenSTA], bg: okcol.lighten(91%), c: okcol)
  line((13.15, 2.00), (13.15, 1.55), stroke: 0.8pt + warm, mark: arrow(warm))

  box_node(draw, (9.8, 0.60), (16.5, 1.55),
    small[SkyWater / IHP 130 nm -> GDSII], bg: warm.lighten(90%), c: warm)
})
