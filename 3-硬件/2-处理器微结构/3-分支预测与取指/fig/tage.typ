// TAGE 的思想：多张表，各自用不同长度的历史和 pc 一起算出下标和标记，标记吻合的表里历史最长的那张给出预测。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  let arrow(..pts, c: ink) = line(..pts, stroke: 1.1pt + c, mark: (end: ">", fill: c, scale: 0.6))
  // 输入
  rect((0, 5.2), (3.6, 7.2), radius: 0.15, stroke: 0.8pt + ink, fill: luma(238))
  content((1.8, 6.2), align(center)[*pc*\ #text(size: 6.5pt)[全局历史（很长）]])
  // 表
  let names = ([基础表\ #text(size: 6.5pt)[只用 pc，无标记]], [表 1\ #text(size: 6.5pt)[历史长度 4]], [表 2\ #text(size: 6.5pt)[历史长度 8]], [表 3\ #text(size: 6.5pt)[历史长度 16]], [表 4\ #text(size: 6.5pt)[历史长度 32]])
  for (i, n) in names.enumerate() {
    let y = 11.2 - i * 2.8
    let hot = i > 0
    rect((7, y), (13.4, y + 2.0), radius: 0.15, stroke: 0.8pt + if hot { accent } else { ink }, fill: if hot { accent.lighten(88%) } else { white })
    content((10.2, y + 1.0), align(center, n))
    arrow((3.6, 6.2), (5.2, 6.2), (5.2, y + 1.0), (7, y + 1.0), c: if hot { accent } else { ink })
    // 标记比较的结果
    let hit = i == 0 or i == 1 or i == 2
    arrow((13.4, y + 1.0), (15.4, y + 1.0), c: if hot { accent } else { ink })
    content((14.4, y + 1.35), text(size: 6.5pt, fill: if hot { accent } else { ink })[#(if i == 0 { "总有结果" } else if hit { "标记吻合" } else { "标记不符" })])
    rect((15.4, y + 0.3), (17.6, y + 1.7), radius: 0.1, stroke: 0.8pt + if hit { accent } else { luma(160) }, fill: if hit { accent.lighten(85%) } else { luma(245) })
    content((16.5, y + 1.0), text(size: 6.5pt, fill: if hit { accent } else { luma(120) })[#(if hit { "给出预测" } else { "没有预测" })])
  }
  // 选择
  rect((19.6, 3.6), (22.8, 9.2), radius: 0.4, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  content((21.2, 6.4), align(center)[取吻合\ 的表中\ 历史最长\ 的那张])
  for i in range(5) { let y = 11.2 - i * 2.8; line((17.6, y + 1.0), (19.6, y + 1.0), stroke: 0.8pt + luma(150)) }
  arrow((22.8, 6.4), (24.4, 6.4))
  content((24.6, 6.4), anchor: "west", [最终的预测])
  content((7, -0.9), anchor: "west", text(size: 6.5pt, fill: accent)[图中的例子：表 1 和表 2 吻合，取历史更长的表 2；没有哪张表吻合时，就取基础表])
})
