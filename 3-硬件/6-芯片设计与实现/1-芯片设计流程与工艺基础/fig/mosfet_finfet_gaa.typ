// 平面 MOSFET 向三维 FinFET、全环绕栅 GAA 纳米片与背面供电演进
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 第一栏：平面 MOSFET
  rect((0, 0), (5.50, 6.40), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((2.75, 5.98), anchor: "center", [平面 MOSFET（28 nm+）])

  rect((0.90, 3.10), (4.60, 3.80), fill: grey, stroke: 0.7pt + ink)
  content((2.75, 3.45), anchor: "center", tiny[硅衬底沟道])
  rect((1.55, 3.80), (3.95, 4.05), fill: warm.lighten(60%), stroke: 0.6pt + warm)
  rect((1.35, 4.05), (4.15, 4.90), fill: bad.lighten(75%), stroke: 0.75pt + bad)
  content((2.75, 4.48), anchor: "center", tiny[顶面单侧金属栅])

  unit(draw, (0.35, 0.45), (5.15, 2.50),
    tiny[仅顶面单侧控流\ 20 nm 以下漏极电场穿透\ 引发 DIBL 短沟道漏电失控],
    bg: white, c: ink.lighten(20%))

  // 第二栏：三维 FinFET
  rect((5.95, 0), (11.45, 6.40), radius: 0.14, fill: grey.lighten(60%), stroke: 0.8pt + accent)
  content((8.70, 5.98), anchor: "center", text(fill: accent)[三维 FinFET（22–3 nm）])

  rect((6.85, 3.00), (10.55, 3.45), fill: grey, stroke: 0.7pt + ink)
  rect((7.20, 3.45), (10.20, 5.05), fill: bad.lighten(78%), stroke: 0.75pt + bad)
  rect((7.65, 3.45), (8.25, 4.65), fill: accent.lighten(55%), stroke: 0.7pt + accent)
  rect((9.15, 3.45), (9.75, 4.65), fill: accent.lighten(55%), stroke: 0.7pt + accent)
  content((8.70, 5.36), anchor: "center", tiny(text(fill: accent)[左顶右三面栅包裹竖直硅鳍]))

  unit(draw, (6.30, 0.45), (11.10, 2.50),
    tiny[三面立体包裹压制亚阈值漏电\ 沟道宽度受整数根硅鳍\ 量子化限制（1, 2, 3 鳍）],
    bg: accent.lighten(93%), c: accent)

  // 第三栏：全环绕栅 GAA 纳米片 + BSPDN
  rect((11.90, 0), (17.40, 6.40), radius: 0.14, fill: grey.lighten(60%), stroke: 0.8pt + okcol)
  content((14.65, 5.98), anchor: "center", text(fill: okcol)[GAA 纳米片（2 nm 级）])

  rect((12.80, 2.85), (16.50, 3.40), fill: warm.lighten(76%), stroke: 0.7pt + warm)
  content((14.65, 3.12), anchor: "center", tiny[背面供电轨 BSPDN])
  rect((13.10, 3.50), (16.20, 5.10), fill: bad.lighten(78%), stroke: 0.75pt + bad)
  for s in range(3) {
    let sy = 3.68 + s * 0.46
    rect((13.55, sy), (15.75, sy + 0.26), fill: okcol.lighten(55%), stroke: 0.65pt + okcol)
  }
  content((14.65, 5.38), anchor: "center", tiny(text(fill: okcol)[360° 四面包裹叠层纳米片]))

  unit(draw, (12.25, 0.45), (17.05, 2.50),
    tiny[四面全环绕控流最强\ 恢复连续可变片宽，背面供电\ 解耦正面信号布线拥塞],
    bg: okcol.lighten(93%), c: okcol)
})
