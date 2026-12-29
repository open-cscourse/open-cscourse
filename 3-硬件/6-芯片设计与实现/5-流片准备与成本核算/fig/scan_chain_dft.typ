#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.4), (7.6, 6.6), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((3.8, 6.15), anchor: "center", bold[扫描触发器 SDFF 内部结构])

  line((0.35, 4.35), (2.25, 4.35), stroke: 0.85pt + ink, mark: arrow(ink))
  content((1.25, 4.72), anchor: "center", small[功能数据 D])

  line((0.35, 3.05), (2.25, 3.05), stroke: 0.9pt + warm, mark: arrow(warm))
  content((1.25, 3.42), anchor: "center", small(text(fill: warm)[扫描输入 SI]))

  boxnode(draw, (2.25, 2.45), (3.85, 4.95),
    [#bold[MUX]\ #tiny[0: D\ 1: SI]],
    bg: white, c: accent)

  line((3.05, 1.35), (3.05, 2.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.05, 0.95), anchor: "center", small(text(fill: accent)[扫描使能 SE (0 功能 / 1 移位)]))

  line((3.85, 3.70), (4.45, 3.70), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (4.45, 2.35), (6.35, 5.05),
    [#bold[DFF]\ #small[边沿触发]\ #tiny[CLK]],
    bg: accent.lighten(90%), c: accent)

  line((6.35, 3.70), (7.30, 3.70), stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.85, 4.10), anchor: "center", small[输出 Q])

  rect((8.1, 0.4), (17.2, 6.6), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((12.65, 6.15), anchor: "center", bold[串联成全芯片移位扫描链])

  boxnode(draw, (9.1, 4.0), (11.1, 5.3), [#bold[SDFF 0]\ #tiny[MUX + DFF]], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (11.7, 4.0), (13.7, 5.3), [#bold[SDFF 1]\ #tiny[MUX + DFF]], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (14.3, 4.0), (16.3, 5.3), [#bold[SDFF 2]\ #tiny[MUX + DFF]], bg: accent.lighten(90%), c: accent)

  line((8.3, 4.65), (9.1, 4.65), stroke: 0.95pt + warm, mark: arrow(warm))
  content((8.65, 5.08), anchor: "center", small(text(fill: warm)[SI]))
  line((11.1, 4.65), (11.7, 4.65), stroke: 0.95pt + warm, mark: arrow(warm))
  line((13.7, 4.65), (14.3, 4.65), stroke: 0.95pt + warm, mark: arrow(warm))
  line((16.3, 4.65), (17.0, 4.65), stroke: 0.95pt + warm, mark: arrow(warm))
  content((16.70, 5.08), anchor: "center", small(text(fill: warm)[SO]))

  boxnode(draw, (8.45, 0.85), (16.85, 2.75),
    [#bold[待测组合逻辑电路]\ #small[SE = 1 串行移位测试，SE = 0 单拍并行捕获]],
    bg: white, c: ink)

  for cx in (9.85, 12.45, 15.05) {
    line((cx, 4.0), (cx, 2.75), stroke: 0.75pt + ink, mark: arrow(ink))
    line((cx + 0.5, 2.75), (cx + 0.5, 4.0), stroke: 0.75pt + accent, mark: arrow(accent))
  }
})
