// 非线性延迟模型 NLDM 按输入转换时间与输出负载电容的二维查表插值
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：级联单元转换时间与电容负载链路
  rect((0, 0), (7.55, 6.60), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((3.78, 6.18), anchor: "center", [门级路径模拟物理量传递])

  unit(draw, (0.40, 4.45), (7.15, 5.75),
    small[前级送入波形跳变斜率\ 输入转换时间 `in_slew` = 20 ps],
    bg: white, c: accent)
  line((3.78, 4.45), (3.78, 3.95), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.40, 2.50), (7.15, 3.95),
    small[标准单元 `INV_X1` 挂载输出总电容\ `out_load` = $C_"wire" + sum C_"pin"$ = 8 fF],
    new: true)
  line((3.78, 2.50), (3.78, 2.00), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (0.40, 0.50), (7.15, 2.00),
    small[查表得传播延迟 $t_"cell"$ = 21.5 ps\ 同步查得输出转换时间 $s_"out"$ 传入下级],
    bg: okcol.lighten(92%), c: okcol)

  // 右侧：二维查找表网格与双线性插值
  rect((8.10, 0), (17.40, 6.60), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((12.75, 6.18), anchor: "center", [`INV_X1` 延迟表 `cell_delay`（单位 ps）])

  let gx = 10.65
  let gy = 2.05
  let cw = 2.08
  let ch = 0.88

  unit(draw, (8.45, gy + 3 * ch), (gx, gy + 4 * ch), tiny[Slew \\ Load], bg: grey, c: ink.lighten(25%))
  let loads = ([4 fF], [12 fF], [28 fF])
  for j in range(3) {
    unit(draw, (gx + j * cw, gy + 3 * ch), (gx + (j + 1) * cw, gy + 4 * ch),
      small[#loads.at(j)], bg: okcol.lighten(88%), c: okcol)
  }

  let slews = ([10 ps], [30 ps], [70 ps])
  let vals = (
    ([14.0], [24.0], [44.0]),
    ([18.0], [30.0], [52.0]),
    ([26.0], [40.0], [68.0]),
  )
  for i in range(3) {
    let ry = gy + (2 - i) * ch
    unit(draw, (8.45, ry), (gx, ry + ch), small[#slews.at(i)], bg: accent.lighten(88%), c: accent)
    for j in range(3) {
      let hi = (i <= 1 and j <= 1)
      unit(draw, (gx + j * cw, ry), (gx + (j + 1) * cw, ry + ch),
        small[#vals.at(i).at(j)],
        bg: if hi { warm.lighten(88%) } else { white },
        c: if hi { warm } else { ink.lighten(35%) })
    }
  }

  // 左上 2x2 中心插值点 (20 ps, 8 fF)
  circle((gx + cw, gy + 2 * ch), radius: 0.14, fill: bad, stroke: 0.9pt + white)
  line((gx + cw, gy + 2 * ch - 0.15), (gx + cw, 1.55), stroke: 0.85pt + bad, mark: arrow(bad))

  unit(draw, (8.45, 0.35), (16.95, 1.60),
    tiny[采样点 (20 ps, 8 fF) 归一化权重 $u = 0.5, v = 0.5$\
    四邻格等权均值 $(14 + 24 + 18 + 30) / 4 = 21.5$ ps],
    bg: bad.lighten(93%), c: bad)
})
