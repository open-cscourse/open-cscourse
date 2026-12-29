#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.3), (7.2, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((3.6, 5.78), anchor: "center", bold[300 mm 晶圆边缘损耗与缺陷])

  let cx = 3.60
  let cy = 3.38
  let rw = 1.88
  circle((cx, cy), radius: rw, fill: rgb("#DCE2E8"), stroke: 0.9pt + ink)
  circle((cx, cy), radius: rw - 0.15, fill: white,
    stroke: (paint: muted, thickness: 0.55pt, dash: "dashed"))

  let dw = 0.53
  let dh = 0.48
  for ix in range(-3, 3) {
    for iy in range(-3, 3) {
      let x0 = cx + ix * dw + 0.03
      let y0 = cy + iy * dh + 0.03
      let x1 = x0 + dw - 0.06
      let y1 = y0 + dh - 0.06
      let rmax = calc.max(
        (x0 - cx) * (x0 - cx) + (y0 - cy) * (y0 - cy),
        calc.max((x1 - cx) * (x1 - cx) + (y0 - cy) * (y0 - cy),
          calc.max((x0 - cx) * (x0 - cx) + (y1 - cy) * (y1 - cy), (x1 - cx) * (x1 - cx) + (y1 - cy) * (y1 - cy)))
      )
      if rmax <= (rw - 0.16) * (rw - 0.16) {
        let is_bad = (ix == -1 and iy == 1) or (ix == -1 and iy == 0) or (ix == 1 and iy == -2)
        rect((x0, y0), (x1, y1),
          fill: if is_bad { bad.lighten(82%) } else { okcol.lighten(84%) },
          stroke: 0.55pt + (if is_bad { bad } else { okcol }))
        if is_bad {
          circle(((x0 + x1) / 2, (y0 + y1) / 2), radius: 0.065, fill: bad, stroke: none)
        }
      }
    }
  }
  content((3.6, 0.92), anchor: "center", small[绿：完好裸片   红：缺陷片   灰：3 mm 禁区])

  rect((7.6, 0.3), (17.8, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((12.7, 5.78), anchor: "center", bold[面积放大导致切出数与良率双降])

  boxnode(draw, (7.95, 4.48), (17.45, 5.28),
    small[75 mm²：总切 829 颗 | 良率 92.86% | 良片 769.8 颗],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (7.95, 3.56), (17.45, 4.36),
    small[162 mm²：总切 367 颗 | 良率 85.40% | 良片 313.4 颗],
    bg: accent.lighten(91%), c: accent)

  boxnode(draw, (7.95, 2.64), (17.45, 3.44),
    small[300 mm²：总切 188 颗 | 良率 75.13% | 良片 141.3 颗],
    bg: warm.lighten(92%), c: warm)

  boxnode(draw, (7.95, 1.72), (17.45, 2.52),
    small[600 mm²：总切 86 颗 | 良率 57.87% | 良片 49.8 颗],
    bg: bad.lighten(91%), c: bad)

  boxnode(draw, (7.95, 0.55), (17.45, 1.55),
    small[$"DPW" approx floor((pi d_"eff"^2) / (4 A) - (pi d_"eff") / sqrt(2 A))$，$quad Y_"NB" = (1 + (D_0 A) / alpha)^(-alpha)$],
    bg: white, c: ink)
})
