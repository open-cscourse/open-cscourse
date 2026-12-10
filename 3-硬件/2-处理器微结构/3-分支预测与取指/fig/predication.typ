// 谓词执行：把分支改写成条件选择。左边用分支，右边两边都算，再由条件选择结果。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  let box(a, b, body, hot: false) = {
    rect(a, b, radius: 0.15, stroke: 0.8pt + (if hot { accent } else { ink }), fill: if hot { accent.lighten(88%) } else { white })
    content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), align(center, body))
  }
  let arrow(..pts, c: ink) = line(..pts, stroke: 1.1pt + c, mark: (end: ">", fill: c, scale: 0.6))
  // 左：分支
  content((4.5, 10.6), text(weight: "bold")[带分支])
  line((4.5, 9.6), (6.3, 8.4), (4.5, 7.2), (2.7, 8.4), close: true, stroke: 0.8pt + ink, fill: white)
  content((4.5, 8.4), text(size: 6.5pt)[c ?])
  arrow((4.5, 10.2), (4.5, 9.6))
  box((0, 4.2), (3.4, 5.6), [x = a])
  box((5.6, 4.2), (9, 5.6), [x = b])
  arrow((2.7, 8.4), (1.7, 8.4), (1.7, 5.6))
  arrow((6.3, 8.4), (7.3, 8.4), (7.3, 5.6))
  content((1.7, 8.8), text(size: 6.5pt)[成立])
  content((7.3, 8.8), text(size: 6.5pt)[不成立])
  arrow((1.7, 4.2), (1.7, 2.8), (4.5, 2.8))
  arrow((7.3, 4.2), (7.3, 2.8), (4.5, 2.8))
  box((2.7, 1.2), (6.3, 2.8), [之后的指令])
  content((4.5, 0.2), text(size: 6.5pt, fill: bad)[预测错了就要冲刷流水线])
  // 右：条件选择
  let x0 = 13
  content((x0 + 4.5, 10.6), text(weight: "bold", fill: accent)[谓词执行：没有分支])
  box((x0, 7.6), (x0 + 3.2, 9.2), [算出 c], hot: true)
  box((x0 + 3.9, 7.6), (x0 + 7.1, 9.2), [取 a])
  box((x0 + 8.0, 7.6), (x0 + 11.2, 9.2), [取 b])
  rect((x0 + 3.0, 3.8), (x0 + 8.2, 5.0), radius: 0.4, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  content((x0 + 5.6, 4.4), text(size: 6.5pt, fill: accent)[由 c 选择 a 或 b])
  arrow((x0 + 1.6, 7.6), (x0 + 1.6, 4.4), (x0 + 3.0, 4.4), c: accent)
  arrow((x0 + 4.6, 7.6), (x0 + 4.6, 5.0))
  arrow((x0 + 9.6, 7.6), (x0 + 9.6, 6.0), (x0 + 6.9, 6.0), (x0 + 6.9, 5.0))
  arrow((x0 + 5.6, 3.8), (x0 + 5.6, 2.8))
  box((x0 + 3.9, 1.2), (x0 + 7.3, 2.8), [x，之后的指令])
  content((x0 + 5.6, 0.2), text(size: 6.5pt, fill: accent)[每次都多做一些工作，但没有冲刷])
})
