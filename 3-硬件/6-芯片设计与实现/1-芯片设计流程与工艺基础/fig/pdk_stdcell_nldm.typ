// 3.6.1 标准单元等高共轨拼接范式与 Liberty (.lib) NLDM 二维查找表插值图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 等高共轨标准单元行与 PDK 视图抽象
  rect((0, 0), (6.85, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 5.90), anchor: "center", [*标准单元等高共轨拼接与 PDK 交付视图*])

  // N-well 与 P-well 背景带
  rect((0.45, 4.10), (6.40, 5.15), fill: warm.lighten(91%), stroke: none)
  rect((0.45, 3.05), (6.40, 4.10), fill: accent.lighten(92%), stroke: none)
  content((6.08, 4.62), anchor: "center", tiny(text(fill: warm)[N 阱\ PMOS]))
  content((6.08, 3.58), anchor: "center", tiny(text(fill: accent)[P 阱\ NMOS]))

  // 顶部 VDD 轨与底部 VSS 轨
  rect((0.35, 5.15), (6.50, 5.45), fill: warn.lighten(78%), stroke: 0.7pt + warn)
  content((3.42, 5.30), anchor: "center", tiny[*连续水平电源轨 $V_"DD"$（M1 金属层）*])

  rect((0.35, 2.75), (6.50, 3.05), fill: ink.lighten(80%), stroke: 0.7pt + ink)
  content((3.42, 2.90), anchor: "center", tiny[*连续水平地线轨 $V_"SS"$（M1 金属层）*])

  // 三个等高不等宽标准单元无缝拼接
  rect((0.55, 3.05), (1.75, 5.15), fill: none, stroke: 0.9pt + ink)
  content((1.15, 4.35), anchor: "center", tiny[*`INV_X1`*])
  content((1.15, 3.80), anchor: "center", tiny[`2` 站点宽])
  rect((0.82, 3.98), (1.02, 4.22), fill: accent.lighten(55%), stroke: 0.5pt + accent)
  rect((1.30, 3.98), (1.50, 4.22), fill: okcol.lighten(55%), stroke: 0.5pt + okcol)

  rect((1.75, 3.05), (3.45, 5.15), fill: none, stroke: 0.9pt + ink)
  content((2.60, 4.35), anchor: "center", tiny[*`NAND2_X2`*])
  content((2.60, 3.80), anchor: "center", tiny[`3` 站点宽])
  rect((2.00, 3.98), (2.20, 4.22), fill: accent.lighten(55%), stroke: 0.5pt + accent)
  rect((2.45, 3.98), (2.65, 4.22), fill: accent.lighten(55%), stroke: 0.5pt + accent)
  rect((2.98, 3.98), (3.18, 4.22), fill: okcol.lighten(55%), stroke: 0.5pt + okcol)

  rect((3.45, 3.05), (5.65, 5.15), fill: none, stroke: 0.9pt + ink)
  content((4.55, 4.35), anchor: "center", tiny[*`BUF_X4`*])
  content((4.55, 3.80), anchor: "center", tiny[`4` 站点宽])
  rect((3.85, 3.98), (4.05, 4.22), fill: accent.lighten(55%), stroke: 0.5pt + accent)
  rect((5.05, 3.98), (5.25, 4.22), fill: okcol.lighten(55%), stroke: 0.5pt + okcol)

  // 固定高度双箭头标注
  line((0.24, 3.05), (0.24, 5.15), stroke: 0.65pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.55))
  content((3.42, 2.46), anchor: "center", tiny[固定行高（`6T` 至 `9T` 轨道高），单元宽为站点整数倍])

  // 下方 PDK 三大数据库卡片
  unit(draw, (0.28, 0.24), (2.32, 2.20),
    tiny[*`.lib` 时序库*\ 延迟与转换时间\ 翻转与漏电功耗\ 供综合与 STA],
    bg: accent.lighten(91%), c: accent)
  unit(draw, (2.44, 0.24), (4.46, 2.20),
    tiny[*`.lef` 抽象库*\ 外框与引脚几何\ 金属阻挡层 `OBS`\ 供布局布线器],
    bg: okcol.lighten(91%), c: okcol)
  unit(draw, (4.58, 0.24), (6.58, 2.20),
    tiny[*`.gds` 版图库*\ 有源区与栅极层\ 接触孔与金属层\ 流片终审合并],
    bg: warn.lighten(92%), c: warn)

  // 右栏 [7.22, 14.15] Liberty (.lib) NLDM 二维双线性插值
  rect((7.22, 0), (14.15, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 5.90), anchor: "center", [*Liberty `.lib` 非线性延迟模型二维插值*])

  // 驱动电路与寄生负载示意
  unit(draw, (7.48, 4.58), (9.58, 5.46),
    tiny[*前级输入波形*\ 输入转换时间\ `in_slew = 20 ps`], bg: white, c: accent)
  line((9.58, 5.02), (10.08, 5.02), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (10.08, 4.58), (11.68, 5.46),
    tiny[*`INV_X1`*\ 查二维表求\ $t_"cell", s_"out"$], new: true)
  line((11.68, 5.02), (12.18, 5.02), stroke: 0.8pt + okcol, mark: arrow(okcol))
  unit(draw, (12.18, 4.58), (13.90, 5.46),
    tiny[*总负载电容*\ $C_"wire" + sum C_"pin"$\ `load = 8 fF`], bg: white, c: okcol)

  // 二维查找表网格
  content((10.68, 4.20), anchor: "center", tiny[*`INV_X1` 传播延迟表 `cell_delay`（单位 `ps`）*])

  let gx = 9.00
  let gy = 1.44
  let cw = 1.46
  let ch = 0.61

  unit(draw, (7.50, gy + 3 * ch), (gx, gy + 4 * ch), tiny[Slew \\ Load], bg: grey, c: ink.lighten(30%))
  let loads = ([`4 fF`], [`12 fF`], [`28 fF`])
  for j in range(3) {
    unit(draw, (gx + j * cw, gy + 3 * ch), (gx + (j + 1) * cw, gy + 4 * ch),
      tiny[*#loads.at(j)*], bg: okcol.lighten(88%), c: okcol)
  }

  let slews = ([`10 ps`], [`30 ps`], [`70 ps`])
  let vals = (
    ([`14.0`], [`24.0`], [`44.0`]),
    ([`18.0`], [`30.0`], [`52.0`]),
    ([`26.0`], [`40.0`], [`68.0`]),
  )
  for i in range(3) {
    let row_y = gy + (2 - i) * ch
    unit(draw, (7.50, row_y), (gx, row_y + ch), tiny[*#slews.at(i)*], bg: accent.lighten(88%), c: accent)
    for j in range(3) {
      let hi = (i <= 1 and j <= 1)
      unit(draw, (gx + j * cw, row_y), (gx + (j + 1) * cw, row_y + ch),
        tiny[#vals.at(i).at(j)],
        bg: if hi { warm.lighten(88%) } else { white },
        c: if hi { warm } else { ink.lighten(35%) })
    }
  }

  // 标注左上 2x2 插值中心点 (20 ps, 8 fF) -> 21.5 ps
  circle((gx + cw, gy + 2 * ch), radius: 0.11, fill: warn, stroke: 0.8pt + white)
  line((gx + cw, gy + 2 * ch - 0.12), (gx + cw, 0.98), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.48, 0.22), (13.90, 0.98),
    tiny[*插值* `(20 ps, 8 fF)`（$u = 0.5, v = 0.5$）得 $t_"cell" = 21.5\ "ps"$\
    同步查 `output_slew` 表得输出转换时间传入下一级],
    bg: warn.lighten(93%), c: warn)
})
