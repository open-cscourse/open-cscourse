#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 4.1), (3.8, 6.2),
    [#bold[黄金网表与 RTL]\ #small[逻辑与器件拓扑基准]],
    bg: panel, c: ink)

  boxnode(draw, (0.0, 1.0), (3.8, 3.1),
    [#bold[布局布线版图]\ #small[GDSII 或 OASIS]],
    bg: accent.lighten(90%), c: accent)

  line((3.8, 2.55), (4.7, 5.75), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.8, 2.05), (4.7, 3.60), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.8, 5.15), (4.7, 3.90), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.8, 1.55), (4.7, 1.45), stroke: 0.8pt + warm, mark: arrow(warm))

  boxnode(draw, (4.7, 4.9), (12.3, 6.6),
    [#bold[设计规则检查 DRC]\ #small[线距包边、天线跳线与二极管保护、抛光金属填充]],
    bg: white, c: accent)

  boxnode(draw, (4.7, 2.75), (12.3, 4.45),
    [#bold[版图原理图一致性 LVS 与形式等价 LEC]\ #small[器件提取核验图同构，布尔求解证明补丁等价]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (4.7, 0.6), (12.3, 2.3),
    [#bold[电学规则 ERC、动态压降与电迁移]\ #small[排查悬空栅与闩锁间距，校核瞬态压降与互连寿命]],
    bg: warm.lighten(92%), c: warm)

  line((12.3, 5.75), (13.2, 4.30), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.3, 3.60), (13.2, 3.60), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.3, 1.45), (13.2, 2.90), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (13.2, 2.1), (17.2, 5.1),
    [#bold[零违例签核放行]\ #small[移交晶圆代工厂\ 刻写全套光刻掩膜]],
    bg: okcol.lighten(90%), c: okcol, w: 1.0pt)
})
