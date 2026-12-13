// 第 4 步：权重 1:2:4:8 的四个任务在一秒的窗口里实际分到的处理器时间。
// 灰色虚线是按权重应当分到的量。数据由 ../code/sim.c 的 weight 负载给出。
#import "common.typ": *
#show: base
#let want = (66.7, 133.3, 266.7, 533.3)
#let data = (
  ([时间片轮转], (252.0, 252.0, 248.0, 248.0)),
  ([彩票调度], (104.0, 164.0, 236.0, 496.0)),
  ([步幅调度], (68.0, 136.0, 267.7, 528.0)),
)
#canvas(length: 1cm, {
  import draw: *
  let h(v) = v / 560.0 * 2.5
  for (gi, row) in data.enumerate() {
    let x0 = gi * 3.5
    content((x0 + 1.3, -0.02), anchor: "north", small(row.at(0)))
    line((x0, 0.25), (x0 + 2.7, 0.25), stroke: 0.7pt + ink)
    for i in range(4) {
      let x = x0 + 0.22 + i * 0.62
      rect((x, 0.25), (x + 0.42, 0.25 + h(row.at(1).at(i))), radius: 0.04,
        stroke: 0.7pt + accent, fill: accent.lighten(72%))
      line((x - 0.05, 0.25 + h(want.at(i))), (x + 0.47, 0.25 + h(want.at(i))),
        stroke: (paint: luma(110), thickness: 0.9pt, dash: "dashed"))
      content((x + 0.21, 0.25 + h(row.at(1).at(i)) + 0.06), anchor: "south",
        text(size: 5.5pt, str(calc.round(row.at(1).at(i)))))
      content((x + 0.21, 0.17), anchor: "north", text(size: 5.5pt, [#calc.pow(2, i)]))
    }
  }
  content((0, 3.2), anchor: "west", small[分到的处理器时间（毫秒），横轴是权重，虚线是按权重应得的量])
})
