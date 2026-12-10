// 1 位预测器：用 pc 的低位做下标，每个下标一位，记住这条分支上一次是否跳转。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  // pc
  content((0, 7.6), anchor: "west", text(weight: "bold")[分支的地址 pc])
  // 高位省略，第 9 到第 2 位做下标（共 256 项），最低两位恒为 0
  rect((0, 5.6), (1.8, 6.6), stroke: 0.8pt + ink, fill: luma(238))
  content((0.9, 6.1), text(size: 6.5pt)[高位 ……])
  for i in range(8) {
    let x = 1.8 + i * 0.9
    rect((x, 5.6), (x + 0.9, 6.6), stroke: 0.8pt + accent, fill: accent.lighten(85%))
    content((x + 0.45, 6.1), text(size: 6.5pt, fill: accent)[#(9 - i)])
  }
  for i in range(2) {
    let x = 9.0 + i * 0.9
    rect((x, 5.6), (x + 0.9, 6.6), stroke: 0.8pt + ink, fill: luma(238))
    content((x + 0.45, 6.1), text(size: 6.5pt)[#(1 - i)])
  }
  content((0, 5.2), anchor: "north-west", text(size: 6.5pt, fill: accent)[第 9 到第 2 位做下标，最低两位恒为 0])
  // 表
  let rows = ((0, 0), (1, 1), (2, 1), (3, 0), (4, 0), (5, 1))
  let sel = 2
  content((12.2, 7.6), anchor: "west", text(weight: "bold")[表：每项一位])
  for (i, (idx, b)) in rows.enumerate() {
    let y = 6.6 - i * 1.0
    rect((12.2, y - 1.0), (14.2, y), stroke: (if idx == sel { 1.6pt + accent } else { 0.8pt + ink }), fill: if idx == sel { accent.lighten(85%) } else { luma(238) })
    content((13.2, y - 0.5), text(fill: if idx == sel { accent } else { ink }, weight: if idx == sel { "bold" } else { "regular" }, [#b]))
    content((12.0, y - 0.5), anchor: "east", text(size: 6.5pt, fill: luma(100))[#idx])
  }
  content((13.2, 0.4), text(size: 6.5pt, fill: luma(100))[……])
  line((8.6, 5.6), (8.6, 4.2), (10.6, 4.2), (10.6, 3.6), (12.2, 3.6), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  content((9.7, 4.25), anchor: "south", text(size: 6.5pt, fill: accent)[下标])
  // 预测
  line((14.2, 3.6), (16.4, 3.6), stroke: 1.4pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  rect((16.4, 2.9), (21.6, 4.3), radius: 0.15, stroke: 0.8pt + ink, fill: white)
  content((19.0, 3.6), align(center)[预测：这一位为 1\ 就预测跳转])
  // 更新
  rect((16.4, 0.4), (21.6, 1.8), radius: 0.15, stroke: 0.8pt + ink, fill: white)
  content((19.0, 1.1), align(center)[分支确认之后\ 把真实结果写进这一位])
  line((16.4, 1.1), (15.4, 1.1), (15.4, 3.0), (14.2, 3.0), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: (end: ">", fill: ink, scale: 0.6))
})
