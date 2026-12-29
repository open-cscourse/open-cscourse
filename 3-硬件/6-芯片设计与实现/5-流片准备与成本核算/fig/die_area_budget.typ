#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.3), (8.6, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((4.3, 5.78), anchor: "center", bold[焊盘受限与核心受限裸片边界])

  rect((0.4, 1.45), (4.1, 5.20), radius: 0.08, fill: white, stroke: 0.9pt + bad)
  content((2.25, 4.90), anchor: "center", tiny(text(fill: bad)[#bold[焊盘受限 MCU]]))
  for i in range(7) {
    let px = 0.78 + i * 0.43
    rect((px, 4.48), (px + 0.24, 4.64), fill: bad.lighten(40%), stroke: none)
    rect((px, 1.62), (px + 0.24, 1.78), fill: bad.lighten(40%), stroke: none)
  }
  for i in range(6) {
    let py = 1.95 + i * 0.40
    rect((0.52, py), (0.68, py + 0.22), fill: bad.lighten(40%), stroke: none)
    rect((3.82, py), (3.98, py + 0.22), fill: bad.lighten(40%), stroke: none)
  }
  rect((0.80, 1.90), (3.70, 4.36), fill: panel,
    stroke: (paint: muted, thickness: 0.55pt, dash: "dashed"))
  boxnode(draw, (1.42, 2.75), (3.08, 3.65), tiny[#bold[核心]\ 0.27 mm²], bg: accent.lighten(88%), c: accent)
  content((2.25, 2.25), anchor: "center", tiny[四周留白浪费])
  content((2.25, 0.90), anchor: "center", tiny[144 焊盘撑至 5.20 mm²])

  rect((4.5, 1.45), (8.2, 5.20), radius: 0.08, fill: white, stroke: 0.9pt + okcol)
  content((6.35, 4.90), anchor: "center", tiny(text(fill: okcol)[#bold[核心受限 AI NPU]]))
  for i in range(5) {
    let px = 4.95 + i * 0.64
    rect((px, 4.48), (px + 0.28, 4.64), fill: okcol.lighten(35%), stroke: none)
    rect((px, 1.62), (px + 0.28, 1.78), fill: okcol.lighten(35%), stroke: none)
  }
  boxnode(draw, (4.85, 1.90), (7.85, 4.36),
    [#small[#bold[高密度核心]]\ #tiny[SRAM 14.17 mm²\ 逻辑 6.94 mm²\ PHY 2.80 mm²]],
    bg: okcol.lighten(88%), c: okcol)
  content((6.35, 0.90), anchor: "center", tiny[核心撑至 26.94 mm²])

  rect((9.0, 0.3), (17.8, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((13.4, 5.78), anchor: "center", bold[核心面积构成与存储主导效应])

  boxnode(draw, (9.35, 4.02), (14.20, 5.28),
    [#small[#bold[SRAM 硬宏]]\ #tiny[14.17 mm² (59.3%)]],
    bg: warm.lighten(88%), c: warm)
  boxnode(draw, (14.27, 4.02), (16.35, 5.28),
    [#tiny[#bold[标准单元]\ 29.0%]],
    bg: accent.lighten(88%), c: accent)
  boxnode(draw, (16.42, 4.02), (17.45, 5.28),
    [#tiny[#bold[PHY]\ 11.7%]],
    bg: white, c: ink)

  boxnode(draw, (9.35, 2.28), (17.45, 3.75),
    [#bold[等效门数 kGE 与 72% 布局利用率]\ #small[预留 28% 白区容纳时钟树缓冲器与布线轨道]],
    bg: white, c: accent)

  boxnode(draw, (9.35, 0.58), (17.45, 2.05),
    [#bold[6T SRAM 位单元微缩放缓]\ #small[附加译码与灵敏放大外围，常占核心过半面积]],
    bg: warm.lighten(92%), c: warm)
})
