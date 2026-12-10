// 2 位饱和计数器的状态图。跳转时向右走一格，不跳转时向左走一格，到两端为止。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.6cm, {
  import draw: *
  let names = ([强不跳转], [弱不跳转], [弱跳转], [强跳转])
  let xs = (0, 5.5, 11, 16.5)
  let r = 1.2
  for i in range(4) {
    let x = xs.at(i)
    let c = if i < 2 { luma(238) } else { accent.lighten(85%) }
    circle((x, 0), radius: r, fill: c, stroke: 1pt + if i < 2 { ink } else { accent })
    content((x, 0.1), text(weight: "bold", size: 9pt)[#("00", "01", "10", "11").at(i)])
    content((x, -r - 0.5), text(size: 7pt, fill: if i < 2 { ink } else { accent })[#names.at(i)])
  }
  // 相邻状态之间：上面一条向右（跳转），下面一条向左（不跳转）
  for i in range(3) {
    let a = xs.at(i) + r * 0.82
    let b = xs.at(i + 1) - r * 0.82
    let hot = i == 1
    let col = if hot { accent } else { ink }
    bezier((a, 0.55), (b, 0.55), (a + 1.0, 1.6), (b - 1.0, 1.6), stroke: 1pt + col, mark: (end: ">", fill: col, scale: 0.6))
    content(((a + b) / 2, 1.75), text(size: 6.5pt, fill: col)[跳转])
    bezier((b, -0.55), (a, -0.55), (b - 1.0, -1.6), (a + 1.0, -1.6), stroke: 1pt + col, mark: (end: ">", fill: col, scale: 0.6))
    content(((a + b) / 2, -1.75), text(size: 6.5pt, fill: col)[不跳转])
  }
  // 两端的自环
  bezier((xs.at(0) - 0.6, 1.05), (xs.at(0) + 0.6, 1.05), (xs.at(0) - 1.8, 3.4), (xs.at(0) + 1.8, 3.4), stroke: 1pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
  content((xs.at(0), 3.0), text(size: 6.5pt)[不跳转])
  bezier((xs.at(3) - 0.6, 1.05), (xs.at(3) + 0.6, 1.05), (xs.at(3) - 1.8, 3.4), (xs.at(3) + 1.8, 3.4), stroke: 1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  content((xs.at(3), 3.0), text(size: 6.5pt, fill: accent)[跳转])
  // 预测
  line((-1.2, -3.6), (6.7, -3.6), stroke: 0.8pt + ink)
  content((2.75, -4.2), text(size: 7pt)[预测不跳转])
  line((9.8, -3.6), (17.7, -3.6), stroke: 0.8pt + accent)
  content((13.75, -4.2), text(size: 7pt, fill: accent)[预测跳转])
})
