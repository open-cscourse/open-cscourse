// Fig 1: Logic synthesis three-stage pipeline
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top 3 input contracts
  box_node(draw, (0.3, 5.7), (5.3, 7.1),
    [可综合 RTL 源码\ #small[`always_ff` / `assign`]], bg: white, c: accent)
  box_node(draw, (6.0, 5.7), (11.0, 7.1),
    [SDC 时序环境约束\ #small[时钟周期与时序例外]], bg: accent.lighten(92%), c: accent)
  box_node(draw, (11.7, 5.7), (16.7, 7.1),
    [Liberty `.lib` 单元库\ #small[面积功耗与 NLDM 表]], bg: okcol.lighten(92%), c: okcol)

  line((2.8, 5.7), (2.8, 4.95), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.5, 5.7), (8.5, 4.95), stroke: 0.8pt + accent, mark: arrow(accent))
  line((14.2, 5.7), (14.2, 4.95), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // Stage 1: Translation
  rect((0.3, 0.3), (5.3, 4.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((2.8, 4.45), anchor: "center", [1. RTL 翻译与精细化])
  box_node(draw, (0.7, 2.85), (4.9, 3.95),
    small[展开参数与定界循环], bg: white, c: ink.lighten(25%))
  line((2.8, 2.85), (2.8, 2.25), stroke: 0.75pt + accent, mark: arrow(accent))
  box_node(draw, (0.7, 0.75), (4.9, 2.20),
    small[推断选择器与触发器\ 输出通用网表 GTECH], bg: white, c: accent)

  line((5.3, 2.6), (6.0, 2.6), stroke: 0.9pt + accent, mark: arrow(accent))

  // Stage 2: AIG optimization
  rect((6.0, 0.3), (11.0, 4.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((8.5, 4.45), anchor: "center", [2. 与非倒相图 AIG 化简])
  // Mini AIG schematic: a, b, c -> OR/AND nodes
  circle((7.2, 1.3), radius: 0.28, fill: white, stroke: 0.75pt + ink)
  content((7.2, 1.3), anchor: "center", tiny[`a`])
  circle((8.5, 1.3), radius: 0.28, fill: white, stroke: 0.75pt + ink)
  content((8.5, 1.3), anchor: "center", tiny[`b`])
  circle((9.8, 1.3), radius: 0.28, fill: white, stroke: 0.75pt + ink)
  content((9.8, 1.3), anchor: "center", tiny[`c`])

  circle((9.15, 2.45), radius: 0.36, fill: accent.lighten(90%), stroke: 0.8pt + accent)
  content((9.15, 2.45), anchor: "center", tiny[`AND`])
  line((8.5, 1.58), (8.95, 2.15), stroke: 0.7pt + ink)
  line((9.8, 1.58), (9.35, 2.15), stroke: 0.7pt + ink)
  circle((8.72, 1.86), radius: 0.08, fill: bad, stroke: none)
  circle((9.58, 1.86), radius: 0.08, fill: bad, stroke: none)

  circle((8.15, 3.55), radius: 0.38, fill: okcol.lighten(88%), stroke: 0.8pt + okcol)
  content((8.15, 3.55), anchor: "center", tiny[`AND`])
  line((7.2, 1.58), (7.92, 3.22), stroke: 0.7pt + ink)
  line((9.15, 2.81), (8.42, 3.25), stroke: 0.7pt + ink)
  circle((8.78, 3.03), radius: 0.08, fill: bad, stroke: none)
  content((8.5, 0.65), anchor: "center", tiny[公因式提取 `a & (b | c)`])

  line((11.0, 2.6), (11.7, 2.6), stroke: 0.9pt + okcol, mark: arrow(okcol))

  // Stage 3: Technology Mapping
  rect((11.7, 0.3), (16.7, 4.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + okcol)
  content((14.2, 4.45), anchor: "center", [3. 标准单元工艺映射])
  box_node(draw, (12.1, 2.85), (16.3, 3.95),
    small[动态规划树覆盖匹配\ 复合门 `AOI21` (6T)], bg: white, c: okcol)
  line((14.2, 2.85), (14.2, 2.25), stroke: 0.75pt + okcol, mark: arrow(okcol))
  box_node(draw, (12.1, 0.75), (16.3, 2.20),
    small[选配 `X1/X2/X4` 驱动\ 输出门级 Verilog 网表], bg: okcol.lighten(92%), c: okcol)
})
