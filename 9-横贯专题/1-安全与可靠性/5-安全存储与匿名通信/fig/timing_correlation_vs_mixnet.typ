// 低延迟洋葱路由时序关联软肋与高延迟混淆网络权衡对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：低延迟洋葱路由时序相关性
  rect((0, 4.35), (17.6, 8.4), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.8, 7.98), anchor: "center", text(fill: redc)[低延迟洋葱路由（即时转发）：保留突发时间指纹，难防全域被动观察者])

  // 入口突发柱状图
  rect((0.5, 4.75), (5.7, 7.45), radius: 0.10, fill: white, stroke: 0.7pt + blue)
  content((3.1, 7.18), anchor: "center", tiny(text(fill: blue)[入口突发包序列 X]))
  let xvals = (2, 18, 0, 25, 1, 0, 19, 3, 22, 10)
  for (i, v) in xvals.enumerate() {
    let bx = 0.8 + i * 0.46
    let bh = v * 0.068
    if bh > 0.01 {
      rect((bx, 5.05), (bx + 0.30, 5.05 + bh), fill: blue.lighten(30%), stroke: 0.4pt + blue)
    }
  }
  line((0.7, 5.05), (5.5, 5.05), stroke: 0.6pt + slate)

  line((5.7, 6.1), (6.5, 6.1), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (6.5, 5.15), (10.7, 7.05),
    small(text(fill: orange)[三跳即时剥壳\ 延迟约 180 ms\ 带宽放大 1.0x]),
    bg: orange_bg, c: orange)

  line((10.7, 6.1), (11.5, 6.1), stroke: 0.85pt + redc, mark: arrow(redc))

  // 出口突发柱状图
  rect((11.5, 4.75), (17.1, 7.45), radius: 0.10, fill: white, stroke: 0.7pt + redc)
  content((14.3, 7.18), anchor: "center", tiny(text(fill: redc)[出口序列 Y（$r approx 0.998$）]))
  let yvals = (2, 17, 1, 24, 2, 0, 19, 3, 21, 11)
  for (i, v) in yvals.enumerate() {
    let bx = 11.85 + i * 0.49
    let bh = v * 0.068
    if bh > 0.01 {
      rect((bx, 5.05), (bx + 0.32, 5.05 + bh), fill: redc.lighten(35%), stroke: 0.4pt + redc)
    }
  }
  line((11.75, 5.05), (16.85, 5.05), stroke: 0.6pt + slate)

  // 下半部：高延迟混淆网络（Mixnet）
  rect((0, 0), (17.6, 4.05), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 3.63), anchor: "center", text(fill: green)[Chaum 混淆网络：批次洗牌、随机延迟与恒定掩护流量消除时序关联])

  boxnode(draw, (0.5, 0.45), (5.7, 3.1),
    small(text(fill: blue)[发送端定速整形\ 真实包 + 掩护空包\ 凑足 30 枚/窗]),
    bg: blue_bg, c: blue)

  line((5.7, 1.78), (6.5, 1.78), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (6.5, 0.45), (10.7, 3.1),
    small(text(fill: green)[混淆节点洗牌\ 指数随机驻留\ 延迟约 1.5 s\ 带宽 3.0x–30x]),
    bg: green_bg, c: green)

  line((10.7, 1.78), (11.5, 1.78), stroke: 0.85pt + green, mark: arrow(green))

  // 出口恒定柱状图
  rect((11.5, 0.45), (17.1, 3.1), radius: 0.10, fill: white, stroke: 0.7pt + green)
  content((14.3, 2.82), anchor: "center", tiny(text(fill: green)[恒定出口流（$r = 0.000$）]))
  for i in range(10) {
    let bx = 11.85 + i * 0.49
    rect((bx, 0.72), (bx + 0.32, 2.42), fill: green.lighten(38%), stroke: 0.4pt + green)
  }
  line((11.75, 0.72), (16.85, 0.72), stroke: 0.6pt + slate)
})
