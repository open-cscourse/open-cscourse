// 第 6 步：线程数从 1 加到 64 时的总吞吐与切换次数。蓝色是吞吐，灰色是切换次数，
// 两条都用自己的刻度。数据由 ../code/t6.c 的 knee 模式测得，每条线程的工作集 1 MiB。
#import "common.typ": *
#show: base
#let ns = (1, 2, 4, 8, 16, 32, 64)
#let tp = (48.0, 114.1, 145.1, 94.0, 64.8, 58.3, 66.6)
#let sw = (27, 18, 274, 1385, 10494, 23940, 43095)
#canvas(length: 1cm, {
  import draw: *
  let px(k) = 0.5 + (calc.log(k) / calc.log(2.0)) * 1.12
  let py(v) = 0.4 + v / 160.0 * 3.0
  let qy(v) = 0.4 + (calc.log(calc.max(v, 1.0) + 1.0) / calc.log(10.0)) / 5.0 * 3.0
  line((0.5, 0.4), (7.4, 0.4), stroke: 0.7pt + ink)
  line((0.5, 0.4), (0.5, 3.6), stroke: 0.7pt + ink)
  for k in ns { content((px(k), 0.25), anchor: "north", small(str(k))) }
  content((3.9, -0.05), anchor: "north", small[线程数（本机有 4 个逻辑处理器）])
  for v in (0, 50, 100, 150) { content((0.4, py(v)), anchor: "east", small(str(v))) }
  content((0.3, 3.75), anchor: "west", small(text(fill: accent, [百万步每秒])))
  content((7.4, 3.75), anchor: "east", small[每轮切换次数])
  for i in range(ns.len() - 1) {
    line((px(ns.at(i)), py(tp.at(i))), (px(ns.at(i + 1)), py(tp.at(i + 1))), stroke: 1.2pt + accent)
    line((px(ns.at(i)), qy(sw.at(i))), (px(ns.at(i + 1)), qy(sw.at(i + 1))),
      stroke: (paint: luma(140), thickness: 1pt, dash: "dashed"))
  }
  for i in range(ns.len()) {
    circle((px(ns.at(i)), py(tp.at(i))), radius: 0.07, fill: accent, stroke: none)
  }
  line((px(4), 0.4), (px(4), 3.5), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((px(4) + 0.08, 3.5), anchor: "north-west", small(text(fill: warn, [拐点在 4])))
  content((px(16), py(64.8) - 0.15), anchor: "north", small[比峰值低 55%])
})
