// 8.3.2 数据受限多轮重复衰减与 DoReMi 超额损失动态配比
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏
  rect((0.0, 0.0), (8.2, 7.6), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((4.1, 7.08), title-txt(orange-s)[多轮重复收益衰减曲线])

  let x0 = 1.25
  let y0 = 2.05
  let pw = 6.15
  let ph = 4.15

  rect((x0, y0), (x0 + pw, y0 + ph), fill: white, stroke: 0.55pt + gray-s)
  line((x0, y0), (x0 + pw + 0.25, y0), stroke: 0.85pt + ink, mark: arr(ink))
  line((x0, y0), (x0, y0 + ph + 0.25), stroke: 0.85pt + ink, mark: arr(ink))
  content((x0 + pw / 2, y0 - 0.55), small[重复轮次 $R$（1 至 16 轮）])
  content((x0 + 1.65, y0 + ph + 0.35), small[等效倍数 $D_("eff") / U$])

  let y_sat = y0 + (5.0 / 8.0) * ph
  line((x0, y_sat), (x0 + pw, y_sat), stroke: (paint: red-s, thickness: 0.75pt, dash: "dashed"))
  content((x0 + 4.45, y_sat + 0.32), small[#text(fill: red-s)[饱和上限 $approx 5 U$]])

  line((x0, y0 + (1.0 / 8.0) * ph), (x0 + (8.0 / 16.0) * pw, y0 + ph), stroke: (paint: gray-s, thickness: 0.8pt, dash: "dotted"))
  content((x0 + 1.85, y0 + 3.65), small[无衰减理想线])

  let pts = ()
  for i in range(0, 46) {
    let r = 1.0 + 15.0 * i / 45.0
    let deff = 1.0 + 4.0 * (1.0 - calc.exp(-(r - 1.0) / 4.0))
    pts.push((x0 + ((r - 1.0) / 15.0) * pw, y0 + (deff / 8.0) * ph))
  }
  line(..pts, stroke: 1.55pt + orange-s)

  let x_r4 = x0 + (3.0 / 15.0) * pw
  line((x_r4, y0), (x_r4, y0 + ph), stroke: (paint: blue-s, thickness: 0.7pt, dash: "dotted"))
  content((x_r4 + 0.75, y0 + 0.55), small[#text(fill: blue-s)[$R_D^* approx 4$ 轮]])

  rbox(draw, (0.35, 0.3), (7.85, 1.25), [逾 4 轮后增益趋零并诱发过拟合], fill: orange-f, stroke-col: orange-s)

  // 右栏
  rect((8.8, 0.0), (17.4, 7.6), radius: 0.18, fill: gray-f, stroke: 0.8pt + blue-s)
  content((13.1, 7.08), title-txt(blue-s)[DoReMi 超额损失动态配比])

  rbox(draw, (9.2, 5.35), (12.9, 6.5), [参考模型\ 基线损失 $ell_("ref", i)$], fill: white, stroke-col: gray-s)
  rbox(draw, (13.3, 5.35), (17.0, 6.5), [代理模型\ 当前损失 $ell_("proxy", i)$], fill: blue-f, stroke-col: blue-s)

  line((11.05, 5.35), (12.3, 4.65), stroke: 0.85pt + gray-s, mark: arr(gray-s))
  line((15.15, 5.35), (13.9, 4.65), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (9.2, 3.4), (17.0, 4.65), [扣除不可约熵，核算超额损失\ $e_i = max(0, ell_("proxy", i) - ell_("ref", i))$], fill: blue-f, stroke-col: blue-s)

  line((13.1, 3.4), (13.1, 2.8), stroke: 0.85pt + green-s, mark: arr(green-s))

  rbox(draw, (9.2, 1.65), (17.0, 2.8), [指数梯度上升加均匀平滑 $epsilon$\ 上调代码与数学等高信息域权重], fill: green-f, stroke-col: green-s)

  line((13.1, 1.65), (13.1, 1.25), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (9.2, 0.3), (17.0, 1.25), [在重复上限内冻结配比交付主模型], fill: white, stroke-col: green-s)
})
