// 3.6.1 前后端芯片设计闭环与后登纳德时代暗硅效应对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 前后端端到端芯片设计流程
  rect((0, 0), (6.85, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.16), anchor: "center", [*芯片前端设计与后端物理实现闭环*])

  // 前端框
  rect((0.22, 3.35), (6.63, 5.82), radius: 0.10, fill: accent.lighten(94%), stroke: 0.75pt + accent)
  content((0.88, 5.56), anchor: "center", tiny(text(fill: accent)[*前端设计*]))

  unit(draw, (0.42, 4.82), (6.15, 5.38),
    tiny[*架构规约、算法建模与 PPA 预算分解*], bg: white, c: accent)
  line((3.28, 4.82), (3.28, 4.54), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.42, 4.00), (3.14, 4.54),
    tiny[*RTL 编码与静态检查*\ 第 3.6.2 节], bg: white, c: accent)
  line((3.14, 4.27), (3.42, 4.27), stroke: 0.75pt + accent, mark: arrow(accent))
  unit(draw, (3.42, 4.00), (6.15, 4.54),
    tiny[*功能验证与 FPGA 原型*\ 第 3.6.3 节], bg: white, c: accent)

  content((3.28, 3.64), anchor: "center", tiny[交付功能冻结的可综合 RTL 与 SDC 约束])
  line((3.28, 3.44), (3.28, 3.04), stroke: 0.85pt + ink, mark: arrow(ink))

  // 后端框
  rect((0.22, 0.22), (6.63, 3.12), radius: 0.10, fill: okcol.lighten(93%), stroke: 0.75pt + okcol)
  content((0.88, 2.86), anchor: "center", tiny(text(fill: okcol)[*后端实现*]))

  unit(draw, (0.42, 2.12), (6.15, 2.66),
    tiny[*逻辑综合（映射门级标准单元网表，第 3.6.4 节）*], bg: white, c: okcol)
  line((3.28, 2.12), (3.28, 1.84), stroke: 0.75pt + okcol, mark: arrow(okcol))

  unit(draw, (0.42, 1.24), (6.15, 1.84),
    tiny[*布图规划、布局、时钟树、布线与多角 STA 签核*], bg: white, c: okcol)
  line((3.28, 1.24), (3.28, 0.96), stroke: 0.75pt + okcol, mark: arrow(okcol))

  unit(draw, (0.42, 0.36), (6.15, 0.96),
    tiny[*物理验证 DRC/LVS 与 GDSII 流片交付（第 3.6.5 节）*], bg: warn.lighten(92%), c: warn)

  // ECO 迭代反馈箭头
  line((6.15, 1.54), (6.46, 1.54), (6.46, 4.27), (6.15, 4.27),
    stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))
  content((6.36, 3.20), anchor: "east", tiny(text(fill: warn)[时序迭代]))

  // 右栏 [7.22, 14.15] 登纳德缩放终结与暗硅效应
  rect((7.22, 0), (14.15, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.16), anchor: "center", [*登纳德缩放终结、功耗墙与暗硅效应*])

  // 上半：经典登纳德缩放
  unit(draw, (7.46, 4.18), (13.90, 5.78),
    align(center)[*经典登纳德理想缩放（约 2005 年以前）*\
      #v(2pt)
      #tiny[尺寸与电容 $times 1 / kappa$，电压 $V_"DD" times 1 / kappa$，频率 $f times kappa$\
      单管动态功耗 $C V_"DD"^2 f times 1 / kappa^2$，*功率密度保持恒定*\
      `100 mm²` 芯片（`400 MTr`）全片 `100%` 可满频翻转]],
    bg: okcol.lighten(92%), c: okcol)

  // 下半：后登纳德功耗墙与暗硅可视化
  rect((7.46, 0.22), (13.90, 3.96), radius: 0.10, fill: white, stroke: 0.8pt + warn)
  content((10.68, 3.68), anchor: "center",
    tiny(text(fill: warn)[*后登纳德时代（漏电钳制 $V_"th"$，$V_"DD"$ 停于 `0.78 V`）*]))

  content((10.68, 3.24), anchor: "center",
    tiny[`100 mm²`、`100 W TDP` 集成 `3200 MTr`（`3.2 GHz`）])

  // 功耗条对比
  content((8.55, 2.76), anchor: "center", tiny[*100 W 热预算分配*])
  rect((7.70, 2.12), (9.82, 2.52), fill: warn.lighten(75%), stroke: 0.7pt + warn)
  content((8.76, 2.32), anchor: "center", tiny[漏电 `34.9 W`])
  rect((9.82, 2.12), (13.68, 2.52), fill: accent.lighten(82%), stroke: 0.7pt + accent)
  content((11.75, 2.32), anchor: "center", tiny[动态余量 `65.1 W`（全开需 `280.4 W`）])

  // 硅片有源 vs 暗硅网格示意（2 x 8 = 16 块，仅 ~23.2% 即 4 块点亮，12 块暗硅）
  content((9.15, 1.74), anchor: "center", tiny[*硅片瞬时点亮占比*])
  for r in range(2) {
    for c in range(8) {
      let idx = r * 8 + c
      let x0 = 7.72 + c * 0.74
      let y0 = 0.74 + (1 - r) * 0.42
      let is_on = idx < 4
      rect((x0, y0), (x0 + 0.68, y0 + 0.36), radius: 0.04,
        fill: if is_on { accent.lighten(72%) } else { ink.lighten(72%) },
        stroke: 0.55pt + (if is_on { accent } else { ink.lighten(25%) }))
      content((x0 + 0.34, y0 + 0.18), anchor: "center",
        tiny(text(fill: if is_on { ink } else { white })[#if is_on [亮] else [暗]]))
    }
  }
  content((10.68, 0.44), anchor: "center",
    tiny[点亮仅 `23.2%`，*暗硅达 `76.8%`* $->$ 转向多核与加速器])
})
