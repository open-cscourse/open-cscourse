// 工艺设计套件 PDK 分层交付物与标准单元等高轨道行拼接结构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：标准单元等高共轨行式拼接
  rect((0, 0), (9.50, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.75, 6.38), anchor: "center", [标准单元固定行高与连续电源地轨拼接])

  // N 阱与 P 阱底色带（右侧留独立标签区，避免与单元框中心重叠）
  rect((0.65, 3.60), (8.05, 5.15), fill: warm.lighten(92%), stroke: none)
  rect((0.65, 2.05), (8.05, 3.60), fill: accent.lighten(93%), stroke: none)
  content((8.72, 4.38), anchor: "center", tiny(text(fill: warm)[N 阱\ PMOS]))
  content((8.72, 2.82), anchor: "center", tiny(text(fill: accent)[P 阱\ NMOS]))

  // 顶部 VDD 轨与底部 VSS 轨
  rect((0.55, 5.15), (8.15, 5.75), fill: bad.lighten(80%), stroke: 0.75pt + bad)
  content((4.35, 5.45), anchor: "center", tiny[连续水平正电源轨 $V_"DD"$（M1 金属层）])

  rect((0.55, 1.45), (8.15, 2.05), fill: ink.lighten(82%), stroke: 0.75pt + ink)
  content((4.35, 1.75), anchor: "center", tiny[连续水平地线轨 $V_"SS"$（M1 金属层）])

  // 三个等高不等宽标准单元框
  rect((0.75, 2.05), (2.55, 5.15), fill: none, stroke: 1.0pt + ink)
  content((1.65, 3.60), anchor: "center", tiny[`INV_X1`\ 2 站点宽])

  rect((2.55, 2.05), (5.05, 5.15), fill: none, stroke: 1.0pt + ink)
  content((3.80, 3.60), anchor: "center", tiny[`NAND2_X2`\ 3 站点宽])

  rect((5.05, 2.05), (7.95, 5.15), fill: none, stroke: 1.0pt + ink)
  content((6.50, 3.60), anchor: "center", tiny[`BUF_X4`\ 4 站点宽])

  // 固定行高双箭头
  line((0.35, 2.05), (0.35, 5.15), stroke: 0.7pt + ink,
    mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.6))
  content((4.75, 0.78), anchor: "center", small[固定轨道行高（6T–9T），站点整数倍宽无缝对齐])

  // 右栏：PDK 三大交付数据库契约
  rect((10.00, 0), (17.40, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.70, 6.38), anchor: "center", [晶圆厂 PDK 分层交付数据库])

  unit(draw, (10.30, 4.40), (17.10, 5.90),
    small[Liberty `.lib` 时序功耗库\ 引脚电容、延迟表与漏电（综合与 STA）],
    bg: accent.lighten(91%), c: accent)

  unit(draw, (10.30, 2.45), (17.10, 3.95),
    small[`.lef` 物理抽象几何库\ 外框、引脚与阻挡层 `OBS`（布局布线）],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (10.30, 0.50), (17.10, 2.00),
    small[`.gds` 全物理版图库\ 有源区、栅极与金属多边形（流片合并）],
    bg: bad.lighten(92%), c: bad)
})
