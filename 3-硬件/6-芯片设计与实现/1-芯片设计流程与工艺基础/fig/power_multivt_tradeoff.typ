// 动态翻转功耗、短路电流与亚阈值漏电随阈值电压的三重权衡及多阈值选型
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：阈值电压与漏电/延迟权衡曲线及三项功耗构成
  rect((0, 0), (8.25, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.12, 6.38), anchor: "center", [CMOS 三项功耗与阈值电压 $V_"th"$ 权衡])

  // 坐标轴与曲线示意区
  line((1.10, 2.55), (7.55, 2.55), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.10, 2.55), (1.10, 5.85), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.35, 2.18), anchor: "center", tiny[阈值电压 $V_"th"$（LVT $->$ SVT $->$ HVT）])

  // 指数衰减亚阈值漏电曲线
  bezier((1.55, 5.60), (4.20, 3.35), (2.40, 4.10), (3.30, 3.55), stroke: 1.3pt + bad)
  bezier((4.20, 3.35), (7.10, 2.75), (5.10, 3.10), (6.10, 2.82), stroke: 1.3pt + bad)
  content((3.65, 5.25), anchor: "west", tiny(text(fill: bad)[亚阈值漏电 $I_"sub" prop 10^(-V_"th" / S)$]))

  // 上升门延迟曲线
  bezier((1.55, 2.95), (7.10, 5.15), (3.60, 3.25), (5.60, 4.15), stroke: 1.3pt + accent)
  content((4.35, 4.55), anchor: "west", tiny(text(fill: accent)[门延迟 $t_"cell"$ 随 $V_"th"$ 升高变慢]))

  unit(draw, (0.40, 0.40), (7.85, 1.90),
    tiny[动态充放电 $alpha C V_"DD"^2 f$ + 慢跳变短路直通 $V_"DD" I_"sc"$\
    + 关态亚阈值指数漏电 $V_"DD" I_"sub"$],
    bg: white, c: ink)

  // 右栏：同外框多阈值 HVT / SVT / LVT 关键路径原位替换
  rect((8.85, 0), (17.40, 6.80), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.12, 6.38), anchor: "center", [同 LEF 外框多阈值关键路径原位替换])

  unit(draw, (9.20, 4.55), (11.65, 5.85),
    tiny[高阈值 HVT\ 延迟 1.00x\ 漏电 1.0x], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (11.90, 4.55), (14.35, 5.85),
    tiny[标准阈值 SVT\ 延迟 0.82x\ 漏电 5.5x], bg: accent.lighten(90%), c: accent)
  unit(draw, (14.60, 4.55), (17.05, 5.85),
    tiny[低阈值 LVT\ 延迟 0.66x\ 漏电 28.0x], bg: bad.lighten(91%), c: bad)

  let stages = (
    ([G1\ LVT], bad), ([G2\ LVT], bad), ([G3\ SVT], accent),
    ([G4\ HVT], okcol), ([G5\ HVT], okcol), ([G6\ HVT], okcol),
  )
  for k in range(6) {
    let sx = 9.20 + k * 1.33
    let (lbl, col) = stages.at(k)
    unit(draw, (sx, 2.70), (sx + 1.12, 4.00), tiny[#lbl], bg: col.lighten(88%), c: col)
    if k < 5 {
      line((sx + 1.12, 3.35), (sx + 1.33, 3.35), stroke: 0.7pt + ink, mark: arrow(ink))
    }
  }

  unit(draw, (9.10, 0.40), (17.15, 2.35),
    tiny[6 级路径目标 515 ps：全 HVT 640.0 ps（17 uW 违例）\
    全 LVT 422.4 ps（漏电 476 uW）\
    混合选型 487.8 ps 达标，漏电 107 uW（省 77.5%）],
    bg: white, c: accent)
})
