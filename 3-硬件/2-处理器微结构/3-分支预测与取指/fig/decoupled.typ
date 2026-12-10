// 解耦的取指前端：预测器把预测出的取指地址放进队列，取指单元按自己的节奏从队列里取。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  let box(a, b, body, hot: false) = {
    rect(a, b, radius: 0.15, stroke: 0.8pt + (if hot { accent } else { ink }), fill: if hot { accent.lighten(88%) } else { white })
    content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), align(center, body))
  }
  let arrow(..pts, c: ink, dash: none) = line(..pts, stroke: (paint: c, thickness: 1.1pt, dash: dash), mark: (end: ">", fill: c, scale: 0.6))
  box((0, 2), (5, 4.4), [分支预测器\ #text(size: 6.5pt)[BTB、方向预测器、RAS]])
  arrow((5, 3.2), (6.4, 3.2))
  // 取指目标队列
  content((10.2, 5.4), text(size: 7pt, weight: "bold", fill: accent)[取指目标队列])
  for i in range(4) {
    rect((6.4 + i * 1.9, 2.4), (6.4 + i * 1.9 + 1.9, 4.0), stroke: 1.3pt + accent, fill: accent.lighten(85%))
    content((6.4 + i * 1.9 + 0.95, 3.2), text(size: 6.5pt, fill: accent)[#("A", "B", "C", "D").at(i)])
  }
  arrow((14.0, 3.2), (15.4, 3.2))
  box((15.4, 2), (20.4, 4.4), [取指单元\ #text(size: 6.5pt)[指令缓存]])
  arrow((20.4, 3.2), (21.8, 3.2))
  content((24.3, 5.4), text(size: 7pt, weight: "bold", fill: accent)[指令队列])
  for i in range(3) {
    rect((21.8 + i * 1.9, 2.4), (21.8 + i * 1.9 + 1.9, 4.0), stroke: 1.3pt + accent, fill: accent.lighten(85%))
  }
  arrow((27.5, 3.2), (28.9, 3.2))
  box((28.9, 2), (34.5, 4.4), [译码与后端\ #text(size: 6.5pt)[执行、提交]])
  // 重定向：后端发现预测错了
  arrow((31.7, 2), (31.7, 0), (2.5, 0), (2.5, 2), c: bad, dash: "dashed")
  content((17.0, 0.1), anchor: "south", text(size: 6.5pt, fill: bad)[预测错误：清空两个队列，预测器从正确的地址重新开始])
  // 说明
  content((0, 6.9), anchor: "west", text(size: 6.5pt)[取指单元因缓存缺失而等待时，预测器仍可继续向前预测，队列里积累的取指地址不会浪费])
})
