// 六种预测器在四个测试程序上的准确率。数据来自 code/test.py 的输出。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#let names = ([总不跳转], [向后跳转], [1 位], [2 位], [gshare], [锦标赛])
#let cols = (luma(205), luma(150), accent.lighten(65%), accent.lighten(35%), accent, accent.darken(35%))
#let progs = (
  ([嵌套循环], (20.7, 79.3, 58.7, 76.7, 91.3, 94.0)),
  ([相关的分支], (46.6, 71.4, 70.0, 70.9, 82.2, 83.4)),
  ([冒泡排序], (15.1, 59.8, 79.1, 84.9, 81.9, 85.4)),
  ([函数调用], (72.1, 85.0, 70.7, 83.6, 96.4, 95.0)),
)
#canvas(length: 0.5cm, {
  import draw: *
  let u = 0.11
  let bw = 0.62
  for t in (0, 25, 50, 75, 100) {
    line((-0.2, t * u), (4 * 4.6, t * u), stroke: 0.4pt + luma(220))
    content((-0.4, t * u), anchor: "east", text(size: 6.5pt, fill: luma(100))[#t])
  }
  content((-2.0, 12.4), anchor: "west", text(size: 7pt)[预测准确率（百分比）])
  for (g, (pn, vals)) in progs.enumerate() {
    let x0 = g * 4.6
    for (i, v) in vals.enumerate() {
      let x = x0 + i * bw
      rect((x, 0), (x + bw - 0.06, v * u), fill: cols.at(i), stroke: none)
    }
    content((x0 + 3 * bw, -0.5), anchor: "north", text(size: 7pt, pn))
  }
  // 图例
  for (i, n) in names.enumerate() {
    let x = i * 3.1
    rect((x, -2.4), (x + 0.5, -1.9), fill: cols.at(i), stroke: none)
    content((x + 0.65, -2.15), anchor: "west", text(size: 6.5pt, n))
  }
})
