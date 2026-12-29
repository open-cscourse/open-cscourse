// 3.5.4 微片三级切分、信用流控闭环与交换时空流水对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：微片切分与信用流控
  rect((0, 3.85), (17.4, 6.25), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.7, 5.88), anchor: "center", small[数据包三级微片切分与上下游信用流控闭环])

  boxnode(draw, (0.35, 4.18), (2.25, 5.45), tiny[头微片 H\ 寻址建路], bg: bad.lighten(88%), c: bad)
  boxnode(draw, (2.42, 4.18), (4.32, 5.45), tiny[体微片 B1\ 数据净荷], bg: accent.lighten(88%), c: accent)
  boxnode(draw, (4.49, 4.18), (6.39, 5.45), tiny[体微片 B2\ 数据净荷], bg: accent.lighten(88%), c: accent)
  boxnode(draw, (6.56, 4.18), (8.46, 5.45), tiny[尾微片 T\ 释放通路], bg: okcol.lighten(88%), c: okcol)

  boxnode(draw, (9.05, 4.18), (11.65, 5.45), tiny[上游路由器\ 信用计数器], bg: white, c: accent)
  boxnode(draw, (14.25, 4.18), (17.05, 5.45), tiny[下游微片浅缓冲\ 深度 $>= T_"CRT"$], bg: white, c: okcol)
  line((11.68, 5.10), (14.22, 5.10), stroke: 0.9pt + accent, mark: arrow(accent))
  content((12.95, 5.40), anchor: "center", tiny(text(fill: accent)[发微片减 1]))
  line((14.22, 4.55), (11.68, 4.55), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((12.95, 4.24), anchor: "center", tiny(text(fill: okcol)[出队回传加 1]))

  // 下半部：时空流水对比
  rect((0, 0), (17.4, 3.60), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.7, 3.22), anchor: "center", small[跨 3 跳传 4 微片包的时空流水对比（横轴为时钟周期）])

  // 左：存储转发 SAF
  rect((0.30, 0.25), (9.45, 2.86), radius: 0.12, fill: white, stroke: 0.7pt + bad.lighten(25%))
  content((4.88, 2.52), anchor: "center", tiny(text(fill: bad)[存储转发：收齐整包再发，耗时 $H times L_f = 12$ 拍]))
  let labs = ("H", "B1", "B2", "T")
  let sw = 0.62
  for h in range(3) {
    let y = 1.78 - h * 0.64
    content((0.92, y + 0.21), anchor: "center", tiny[跳#str(h + 1)])
    for f in range(4) {
      let xx = 1.48 + (h * 4 + f) * sw
      boxnode(draw, (xx, y), (xx + sw - 0.05, y + 0.44), tiny[#labs.at(f)], bg: bad.lighten(88%), c: bad, w: 0.6pt)
    }
  }

  // 右：虚拟直通与虫孔交换
  rect((9.65, 0.25), (17.15, 2.86), radius: 0.12, fill: white, stroke: 0.7pt + okcol.lighten(25%))
  content((13.40, 2.52), anchor: "center", tiny(text(fill: okcol)[虫孔与虚拟直通：流水耗时 $H + L_f - 1 = 6$ 拍]))
  for h in range(3) {
    let y = 1.78 - h * 0.64
    content((10.45, y + 0.21), anchor: "center", tiny[跳#str(h + 1)])
    for f in range(4) {
      let xx = 11.05 + (h + f) * 0.72
      let fc = if f == 0 { bad.lighten(86%) } else if f == 3 { okcol.lighten(86%) } else { accent.lighten(86%) }
      boxnode(draw, (xx, y), (xx + 0.66, y + 0.44), tiny[#labs.at(f)], bg: fc, c: accent, w: 0.6pt)
    }
  }
})
