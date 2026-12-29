// 登纳德缩放终结、功耗墙与后登纳德时代暗硅效应定量对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：经典登纳德恒定功率密度缩放
  rect((0, 0), (8.25, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.12, 6.38), anchor: "center", [经典登纳德缩放（45 nm 基线，400 MTr）])

  unit(draw, (0.40, 4.45), (7.85, 5.95),
    small[尺寸与电容 $times 1 / kappa$，电压 $V_"DD" times 1 / kappa$，频率 $times kappa$\
    单管功率 $times 1 / kappa^2$，单位面积功率密度恒定],
    bg: okcol.lighten(92%), c: okcol)

  content((4.12, 4.02), anchor: "center", tiny[100 mm² 芯片，1.00 V，2.0 GHz，100 W 热预算])
  rect((0.55, 3.05), (1.35, 3.65), fill: bad.lighten(72%), stroke: 0.7pt + bad)
  rect((1.35, 3.05), (7.70, 3.65), fill: okcol.lighten(82%), stroke: 0.7pt + okcol)
  content((4.52, 3.35), anchor: "center", tiny[动态功耗 96.0 W（静态漏电仅 3.2 W）])

  for r in range(2) {
    for c in range(4) {
      let x0 = 0.75 + c * 1.75
      let y0 = 1.05 + (1 - r) * 0.85
      rect((x0, y0), (x0 + 1.50, y0 + 0.65), radius: 0.08,
        fill: okcol.lighten(75%), stroke: 0.65pt + okcol)
      content((x0 + 0.75, y0 + 0.32), anchor: "center", tiny[满频点亮])
    }
  }
  content((4.12, 0.52), anchor: "center", small(text(fill: okcol)[100% 硅片可同时满频翻转（暗硅 0%）]))

  // 右栏：后登纳德时代供电停滞与暗硅效应
  rect((8.95, 0), (17.40, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.18, 6.38), anchor: "center", [后登纳德时代（微缩三代，3200 MTr）])

  unit(draw, (9.35, 4.45), (17.00, 5.95),
    small[室温亚阈值漏电钳制阈值电压下探\
    供电停于 0.78 V（3.2 GHz），全开动态需 280.4 W],
    bg: bad.lighten(93%), c: bad)

  content((13.18, 4.02), anchor: "center", tiny[100 W 热预算：漏电 34.9 W + 动态余量 65.1 W])
  rect((9.45, 3.05), (12.15, 3.65), fill: bad.lighten(76%), stroke: 0.7pt + bad)
  content((10.80, 3.35), anchor: "center", tiny[漏电 34.9 W])
  rect((12.15, 3.05), (16.90, 3.65), fill: accent.lighten(82%), stroke: 0.7pt + accent)
  content((14.52, 3.35), anchor: "center", tiny[动态余量 65.1 W])

  for r in range(2) {
    for c in range(8) {
      let idx = r * 8 + c
      let x0 = 9.45 + c * 0.94
      let y0 = 1.05 + (1 - r) * 0.85
      let on = idx < 4
      rect((x0, y0), (x0 + 0.80, y0 + 0.65), radius: 0.06,
        fill: if on { accent.lighten(72%) } else { ink.lighten(72%) },
        stroke: 0.6pt + (if on { accent } else { ink.lighten(25%) }))
      content((x0 + 0.40, y0 + 0.32), anchor: "center",
        tiny(text(fill: if on { ink } else { white })[#if on [亮] else [暗]]))
    }
  }
  content((13.18, 0.52), anchor: "center", small(text(fill: bad)[仅点亮 23.2%，高达 76.8% 硅片被迫暗硅休眠]))
})
