// 四个测试程序在前端逐步改进的流水线上的 CPI（纵轴从 1 开始，1 是理想值）。数据来自 code/test.py 的输出。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#let names = ([总不跳转，不预测], [译码级用 gshare 预测], [再加 BTB], [再加返回地址栈])
#let cols = (luma(190), accent.lighten(60%), accent.lighten(20%), accent.darken(25%))
#let progs = (
  ([嵌套循环], (1.500, 1.283, 1.124, 1.124)),
  ([相关的分支], (1.671, 1.531, 1.504, 1.504)),
  ([冒泡排序], (1.795, 1.582, 1.333, 1.333)),
  ([函数调用], (1.500, 1.366, 1.216, 1.160)),
)
#canvas(length: 0.5cm, {
  import draw: *
  let u = 12.0
  let bw = 0.9
  for t in (1.0, 1.2, 1.4, 1.6, 1.8) {
    let y = (t - 1.0) * u
    line((-0.2, y), (4 * 4.8, y), stroke: 0.4pt + luma(220))
    content((-0.4, y), anchor: "east", text(size: 6.5pt, fill: luma(100))[#str(t)])
  }
  content((-2.0, 10.4), anchor: "west", text(size: 7pt)[每条指令平均的周期数 CPI])
  for (g, (pn, vals)) in progs.enumerate() {
    let x0 = g * 4.8
    for (i, v) in vals.enumerate() {
      let x = x0 + i * bw
      rect((x, 0), (x + bw - 0.08, (v - 1.0) * u), fill: cols.at(i), stroke: none)
      content((x + (bw - 0.08) / 2, (v - 1.0) * u + 0.1), anchor: "south", text(size: 5.5pt, [#{ let t = str(calc.round(v * 100)); t.slice(0, 1) + "." + t.slice(1) }]))
    }
    content((x0 + 2 * bw, -0.5), anchor: "north", text(size: 7pt, pn))
  }
  for (i, n) in names.enumerate() {
    let x = i * 5.6
    rect((x, -2.4), (x + 0.5, -1.9), fill: cols.at(i), stroke: none)
    content((x + 0.65, -2.15), anchor: "west", text(size: 6.5pt, n))
  }
})
