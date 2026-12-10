// 分支目标缓冲（BTB）：以取指地址 pc 查表，命中就直接给出上一次跳转的目标，在取指级就改变取指方向。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  let arrow(..pts, c: accent) = line(..pts, stroke: 1.3pt + c, mark: (end: ">", fill: c, scale: 0.6))
  // 取指地址 pc 分成三段
  content((0, 10.4), anchor: "west", text(weight: "bold")[取指地址 pc])
  rect((0, 8.6), (2.4, 9.8), stroke: 0.8pt + ink, fill: luma(238)); content((1.2, 9.2), text(size: 6.5pt)[标记部分])
  rect((2.4, 8.6), (4.8, 9.8), stroke: 0.8pt + accent, fill: accent.lighten(85%)); content((3.6, 9.2), text(size: 6.5pt, fill: accent)[下标])
  rect((4.8, 8.6), (6.0, 9.8), stroke: 0.8pt + ink, fill: luma(238)); content((5.4, 9.2), text(size: 6.5pt)[00])
  // 表
  content((10.0, 10.4), anchor: "west", text(weight: "bold")[BTB：每项记一条跳转过的指令])
  content((11.2, 9.5), text(size: 6.5pt, fill: luma(100))[标记])
  content((14.6, 9.5), text(size: 6.5pt, fill: luma(100))[上一次跳转的目标])
  let rows = ((0, "0x040", "0x010"), (1, "0x144", "0x100"), (2, "0x208", "0x230"), (3, "0x30c", "0x2f0"))
  let sel = 3
  for (i, (idx, tag, tgt)) in rows.enumerate() {
    let y = 9.0 - i * 1.0
    let hot = idx == sel
    let st = if hot { 1.5pt + accent } else { 0.8pt + ink }
    let fl = if hot { accent.lighten(85%) } else { luma(238) }
    rect((10.0, y - 1.0), (12.6, y), stroke: st, fill: fl)
    rect((12.6, y - 1.0), (16.5, y), stroke: st, fill: fl)
    content((11.3, y - 0.5), text(size: 6.5pt, fill: if hot { accent } else { ink }, raw(tag)))
    content((14.55, y - 0.5), text(size: 6.5pt, fill: if hot { accent } else { ink }, raw(tgt)))
    content((9.8, y - 0.5), anchor: "east", text(size: 6.5pt, fill: luma(100))[#idx])
  }
  arrow((3.6, 8.6), (3.6, 5.5), (10.0, 5.5))
  content((6.6, 5.55), anchor: "south", text(size: 6.5pt, fill: accent)[下标])
  // 标记比较
  circle((11.3, 1.2), radius: 0.8, stroke: 1.3pt + accent, fill: accent.lighten(88%)); content((11.3, 1.2), text(fill: accent, weight: "bold")[=])
  arrow((1.2, 8.6), (1.2, 1.2), (10.5, 1.2))
  content((5.0, 1.25), anchor: "south", text(size: 6.5pt, fill: accent)[pc 的标记部分])
  arrow((11.3, 5.0), (11.3, 2.0))
  content((11.1, 3.5), anchor: "east", text(size: 6.5pt, fill: accent)[读出的标记])
  // 选择下一个 pc
  rect((19.5, 2.0), (20.5, 7.6), radius: 0.4, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  arrow((6.0, 9.2), (6.8, 9.2), (6.8, 11.4), (18.5, 11.4), (18.5, 6.9), (19.5, 6.9), c: ink)
  content((12.0, 11.4), anchor: "south", text(size: 6.5pt)[pc+4（未命中时）])
  arrow((16.5, 5.5), (17.5, 5.5), (17.5, 3.0), (19.5, 3.0))
  content((17.35, 4.7), anchor: "east", text(size: 6.5pt, fill: accent)[目标])
  arrow((12.1, 1.2), (20.0, 1.2), (20.0, 2.0))
  content((16.0, 1.25), anchor: "south", text(size: 6.5pt, fill: accent)[相同才算命中])
  arrow((20.5, 4.8), (22.4, 4.8))
  content((22.6, 4.8), anchor: "west", [下一个 pc])
})
