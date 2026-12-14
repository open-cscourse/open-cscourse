// 第 2 步：每步的计算时间与每进程的批量成正比，通信时间却与它无关。双对数坐标，
// 数据取自 ../code/d2.c 在两个进程下的实测，虚线是环形全归约模型给出的通信时间。
#import "common.typ": *
#show: base
#let bs = (1, 2, 4, 8, 16, 32, 64)
#let comp = (3.757, 8.558, 15.968, 27.872, 45.458, 101.669, 196.330)
#let comm = (3.187, 5.003, 4.849, 3.703, 3.228, 3.066, 3.213)
#canvas(length: 1cm, {
  import draw: *
  let w = 6.4
  let h = 4.0
  let px(b) = calc.log(b, base: 2) / 6.0 * w
  let py(v) = calc.log(v, base: 2) / 8.0 * h
  line((0, 0), (w + 0.2, 0), stroke: 0.7pt + ink)
  line((0, 0), (0, h + 0.2), stroke: 0.7pt + ink)
  for b in bs { content((px(b), -0.12), anchor: "north", tiny[#b]) }
  for v in (1, 4, 16, 64, 256) { content((-0.1, py(v)), anchor: "east", tiny[#v]) }
  content((w / 2, -0.52), anchor: "north", small[每个进程分到的样本数])
  content((-0.72, h / 2), anchor: "south", small[毫秒], angle: 90deg)
  // 计算时间
  for i in range(6) {
    line((px(bs.at(i)), py(comp.at(i))), (px(bs.at(i + 1)), py(comp.at(i + 1))),
      stroke: 1.2pt + accent)
  }
  for i in range(7) { circle((px(bs.at(i)), py(comp.at(i))), radius: 0.055, fill: accent, stroke: none) }
  // 通信时间
  for i in range(6) {
    line((px(bs.at(i)), py(comm.at(i))), (px(bs.at(i + 1)), py(comm.at(i + 1))),
      stroke: 1.2pt + warn)
  }
  for i in range(7) { circle((px(bs.at(i)), py(comm.at(i))), radius: 0.055, fill: warn, stroke: none) }
  line((0, py(3.845)), (w, py(3.845)), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"))
  content((w - 0.05, py(3.845) + 0.1), anchor: "south-east", tiny[模型 3.85 毫秒])
  content((px(64), py(196.33) + 0.12), anchor: "south-east", small(text(fill: accent)[计算]))
  content((px(64), py(3.213) - 0.14), anchor: "north-east", small(text(fill: warn)[通信]))
  circle((px(1.25), py(4.5)), radius: 0.13, stroke: 1pt + ink, fill: none)
  content((px(1.6), py(7.5)), anchor: "west", tiny[两条线在这里交叉])
  content((-0.9, -0.75), anchor: "north-west", note(9.6cm)[同一个模型、同一台机器，横轴只改每个进程分到的样本数。计算时间从 3.8 毫秒涨到 196 毫秒，通信时间始终在 3 到 5 毫秒之间，因为要搬的字节数只由参数量决定。交叉点落在一两个样本上，这是本机每字节带宽只配得上 0.93 次浮点运算的结果。])
})
