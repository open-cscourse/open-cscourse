// 第 0 步：必须连续地装入时的外部碎片，以及紧凑化。
// 布局取自 ../code/m0.c 首次适配跑到后期的一个典型时刻：十个在用的块、三个空洞。
#import "common.typ": *
#show: base
#let W = 12.4
#let K = W / 1024.0                                 // 一个 KiB 占的画布宽度
#let blocks = ((96, true), (44, false), (152, true), (128, true), (32, false), (184, true),
  (72, true), (37, false), (120, true), (88, true), (71, true))
#canvas(length: 1cm, {
  import draw: *
  // 上面一行：当前的内存，灰色是在用的块，蓝色是空洞
  let x = 0.0
  for (sz, used) in blocks {
    let w = sz * K
    rect((x, 1.5), (x + w, 2.3), stroke: 0.7pt + (if used { ink } else { accent }),
      fill: if used { grey } else { accent.lighten(80%) })
    if w > 0.5 { content((x + w / 2, 1.9), tiny[#sz]) }
    x = x + w
  }
  content((0, 2.45), anchor: "south-west",
    small[内存共 1024 KiB：十个在用的块（灰）与三个空洞（蓝），空闲合计 113 KiB])
  // 要装入的任务
  rect((0, 0.3), (120 * K, 1.0), stroke: 1pt + warn, fill: warn.lighten(88%))
  content((120 * K + 0.2, 0.65), anchor: "west",
    small(text(fill: warn)[下一个任务要 120 KiB，44、32、37 没有一个单独装得下它]))
  // 下面一行：紧凑化之后
  let y0 = -1.4
  let x2 = 0.0
  for (sz, used) in blocks {
    if used {
      let w = sz * K
      rect((x2, y0), (x2 + w, y0 + 0.8), stroke: 0.7pt + ink, fill: grey)
      if w > 0.5 { content((x2 + w / 2, y0 + 0.4), tiny[#sz]) }
      x2 = x2 + w
    }
  }
  rect((x2, y0), (W, y0 + 0.8), stroke: 0.7pt + accent, fill: accent.lighten(80%))
  content(((x2 + W) / 2, y0 + 0.4), tiny[113])
  content((0, y0 - 0.15), anchor: "north-west",
    small[紧凑化之后三个空洞并成一块，这一次搬了 815 KiB。])
  line((152 * K, 1.45), (96 * K, y0 + 0.85), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"),
    mark: arrow(warn))
})
