// 锦标赛预测器：两个预测器各自给出预测，选择器按分支的地址决定听谁的。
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
  box((0, 3), (3.2, 5), [*pc*\ #text(size: 6.5pt)[全局历史]])
  box((6, 6.2), (12.4, 8.2), [预测器 A\ #text(size: 6.5pt)[2 位计数器，看分支自己]])
  box((6, 0), (12.4, 2), [预测器 B\ #text(size: 6.5pt)[gshare，看全局历史]])
  box((6, 3.1), (12.4, 5.1), [选择器表\ #text(size: 6.5pt)[以 pc 为下标的 2 位计数器]], hot: true)
  arrow((3.2, 4.5), (4.6, 4.5), (4.6, 7.2), (6, 7.2))
  arrow((3.2, 4.0), (4.6, 4.0), (4.6, 1.0), (6, 1.0))
  arrow((3.2, 4.0), (6, 4.0), c: accent)
  // 多路选择器
  rect((15.2, 3.4), (16.2, 6.4), radius: 0.4, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  content((15.7, 4.9), text(size: 6.5pt)[选])
  arrow((12.4, 7.2), (13.4, 7.2), (13.4, 5.9), (15.2, 5.9))
  arrow((12.4, 1.0), (14.0, 1.0), (14.0, 3.9), (15.2, 3.9))
  line((12.4, 4.1), (15.7, 4.1), (15.7, 3.4), stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  arrow((16.2, 4.9), (18.2, 4.9))
  box((18.2, 4.0), (22.6, 5.8), [最终的预测])
  // 更新
  content((6, -1.2), anchor: "west", text(size: 6.5pt, fill: accent)[分支确认之后：A 和 B 都用真实结果训练；两者预测不同时，选择器向预测对的一方靠拢])
})
