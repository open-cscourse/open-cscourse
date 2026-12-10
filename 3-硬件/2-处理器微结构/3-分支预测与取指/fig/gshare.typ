// gshare：全局历史与 pc 的低位异或，得到 2 位计数器表的下标。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  let bits(x0, y, vals, c, fillc) = {
    for (i, v) in vals.enumerate() {
      rect((x0 + i * 1.0, y), (x0 + i * 1.0 + 1.0, y + 1.0), stroke: 0.8pt + c, fill: fillc)
      content((x0 + i * 1.0 + 0.5, y + 0.5), text(size: 7pt, fill: c)[#v])
    }
  }
  // 全局历史寄存器
  content((0, 8.0), anchor: "west", text(weight: "bold", fill: accent)[全局历史寄存器：最近 5 次分支的结果])
  bits(0, 6.6, (0, 1, 1, 0, 1), accent, accent.lighten(85%))
  content((0, 6.3), anchor: "north-west", text(size: 6.5pt, fill: accent)[最旧])
  content((5, 6.3), anchor: "north-east", text(size: 6.5pt, fill: accent)[最新])
  // 新结果移入
  line((6.8, 7.1), (5.2, 7.1), stroke: 1.2pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  content((7.0, 7.1), anchor: "west", text(size: 6.5pt, fill: accent)[确认后移入新结果])
  // pc 的低位
  content((0, 4.3), anchor: "west", text(weight: "bold")[pc 的第 6 到第 2 位])
  bits(0, 2.9, (1, 0, 1, 1, 0), ink, luma(238))
  // 异或
  let cx = 8.4
  circle((cx, 4.6), radius: 0.7, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  content((cx, 4.6), text(size: 9pt, fill: accent, weight: "bold")[⊕])
  line((2.5, 6.6), (2.5, 5.9), (cx, 5.9), (cx, 5.3), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  line((5.2, 3.4), (cx, 3.4), (cx, 3.9), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  // 表
  content((13.6, 8.0), anchor: "west", text(weight: "bold")[2 位计数器表])
  let rows = ((0, 1), (1, 0), (2, 3), (3, 2), (4, 0), (5, 1))
  let sel = 3
  for (i, (idx, v)) in rows.enumerate() {
    let y = 7.2 - i * 1.0
    rect((13.6, y - 1.0), (15.8, y), stroke: if idx == sel { 1.6pt + accent } else { 0.8pt + ink }, fill: if idx == sel { accent.lighten(85%) } else { luma(238) })
    content((14.7, y - 0.5), text(fill: if idx == sel { accent } else { ink }, weight: if idx == sel { "bold" } else { "regular" })[#v])
    content((13.4, y - 0.5), anchor: "east", text(size: 6.5pt, fill: luma(100))[#idx])
  }
  line((cx + 0.7, 4.6), (12.0, 4.6), (12.0, 3.7), (13.6, 3.7), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  content((10.2, 4.6), anchor: "south", text(size: 6.5pt, fill: accent)[下标])
  line((15.8, 3.7), (17.6, 3.7), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  rect((17.6, 2.9), (22.4, 4.5), radius: 0.15, stroke: 0.8pt + ink, fill: white)
  content((20.0, 3.7), align(center)[计数器为 2 或 3\ 就预测跳转])
})
