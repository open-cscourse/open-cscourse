// 3.6.5 300 mm 晶圆 DPW、负二项式良率模型、NRE 摊薄与单芯片对比四芯粒成本核算图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 300 mm 晶圆几何切割与缺陷聚类良率
  rect((0, 0), (6.85, 6.80), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.48), anchor: "center", [*300 mm 晶圆切割与缺陷良率模型*])

  let cx = 1.88
  let cy = 4.40
  let rw = 1.45
  circle((cx, cy), radius: rw, fill: grey.lighten(20%), stroke: 0.9pt + ink)
  circle((cx, cy), radius: rw - 0.10, fill: white,
    stroke: (paint: ink.lighten(40%), thickness: 0.55pt, dash: "dashed"))

  let dw = 0.42
  let dh = 0.38
  for ix in range(-3, 3) {
    for iy in range(-3, 3) {
      let x0 = cx + ix * dw + 0.02
      let y0 = cy + iy * dh + 0.02
      let x1 = x0 + dw - 0.04
      let y1 = y0 + dh - 0.04
      let r2 = calc.max(
        (x0 - cx) * (x0 - cx) + (y0 - cy) * (y0 - cy),
        calc.max((x1 - cx) * (x1 - cx) + (y0 - cy) * (y0 - cy),
          calc.max((x0 - cx) * (x0 - cx) + (y1 - cy) * (y1 - cy), (x1 - cx) * (x1 - cx) + (y1 - cy) * (y1 - cy)))
      )
      if r2 <= (rw - 0.11) * (rw - 0.11) {
        let bad = (ix == -1 and iy == 1) or (ix == -1 and iy == 0) or (ix == 1 and iy == -2)
        rect((x0, y0), (x1, y1),
          fill: if bad { warn.lighten(82%) } else { okcol.lighten(84%) },
          stroke: 0.5pt + (if bad { warn } else { okcol }))
        if bad {
          circle(((x0 + x1) / 2, (y0 + y1) / 2), radius: 0.055, fill: warn, stroke: none)
        }
      }
    }
  }
  content((cx, 2.72), anchor: "center", tiny[*绿良片 / 红缺陷 / 灰废边*])

  // 晶圆右半侧公式说明框 [3.52, 6.58], 宽 3.06 cm
  unit(draw, (3.52, 2.52), (6.58, 6.12),
    align(center)[*裸片数与良率定律*\
      #tiny[有效直径 $d_"eff" = 294 "mm"$\
      $"DPW" approx (pi d_"eff"^2)/(4 A) - (pi d_"eff")/sqrt(2 A)$\
      负二项式聚类良率\
      $Y = (1 + (D_0 A) / alpha)^(-alpha)$\
      良片 $"GDPW" = "DPW" dot Y$\
      硅成本 $C_"die" = C_"w" / "GDPW"$]],
    bg: white, c: accent)

  // 左下 NRE vs MPW 拼车经济学
  unit(draw, (0.28, 0.24), (6.58, 2.34),
    align(center)[*MPW 拼车对比专用全掩膜 NRE 摊薄*\
      #tiny[*`MPW` 拼车*多设计共享曝光场，分摊掩膜费至 `$3.5` 万\
      *专用掩膜*独占 `$320` 万 `NRE`，单颗可变成本降至 `$25`\
      出货越过 *`8,013` 颗平衡点*后，百万量产均摊仅 `$28.2`]],
    bg: white, c: ink)

  // 右栏 [7.22, 14.15] 大芯片超线性成本陡增与芯粒解耦经济学
  rect((7.22, 0), (14.15, 6.80), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.48), anchor: "center", [*大芯片超线性成本与四芯粒解耦收益*])

  unit(draw, (7.48, 4.40), (13.88, 6.12),
    align(center)[*单颗 `600 mm²` 大芯片（逼近光刻版极限）*\
      #tiny[`$16,000` 晶圆（$D_0 = 0.10 /"cm"^2, alpha = 3$）仅切 `86` 颗\
      大面积令良率跌至 *`57.87%`*，仅获 `49.77` 颗良片\
      *单颗裸片硅制造成本高达 `$321.49`*]],
    bg: warn.lighten(92%), c: warn)

  line((8.90, 4.40), (8.90, 3.98), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((9.10, 4.19), anchor: "west", tiny(text(fill: okcol)[拆为 `4` 颗芯粒（含 `8%` 互连面积开销）]))

  unit(draw, (7.48, 2.16), (13.88, 3.96),
    align(center)[*`4 × 162 mm²` 芯粒解耦加先进封装*\
      #tiny[小面积每片切出 `DPW = 367` 颗，良率升至 *`85.40%`*\
      收获 `313.43` 颗良片，单颗小芯粒裸片仅 `$51.05`\
      加 `$28.00` 合封费后*总成本 `$232.20`（净省 `27.8%`）*]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (7.48, 0.24), (13.88, 1.94),
    align(center)[*面积超线性成本定律与芯粒架构动机*\
      #tiny[面积翻倍同时遭遇*切出数减半*与*良率下滑*双重惩罚\
      将巨型芯片拆为高良率计算芯粒与 `I/O` 芯粒势在必行]],
    bg: white, c: accent)
})
