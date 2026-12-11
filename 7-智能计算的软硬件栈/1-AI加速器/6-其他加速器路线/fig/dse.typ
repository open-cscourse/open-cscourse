// 左：内积加速器四个设计点的周期数。右：把参数全部展开以后的设计空间与帕累托前沿。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：四个设计点
  content((1.9, 4.9), strong(small[四个设计点的周期数]))
  let vals = ((14912, [顺序]), (9557, [流水]), (4821, [并行 2]), (4532, [并行 4]))
  for (i, (v, lbl)) in vals.enumerate() {
    let hh = v / 14912 * 2.6
    rect((0.2 + i * 0.95, 1.0), (0.2 + i * 0.95 + 0.62, 1.0 + hh), radius: 0.04,
      fill: if i == 0 { luma(225) } else { accent.lighten(70%) },
      stroke: 0.5pt + if i == 0 { ink } else { accent })
    content((0.2 + i * 0.95 + 0.31, 1.0 + hh + 0.06), anchor: "south", text(size: 5.5pt)[#v])
    content((0.2 + i * 0.95 + 0.31, 0.88), anchor: "north", text(size: 5.5pt, lbl))
  }
  line((0.1, 1.0), (3.9, 1.0), stroke: 0.6pt + ink)
  // 右：整个设计空间
  let bx = 5.2
  content((bx + 2.4, 4.9), strong(small[把参数全部展开以后的设计空间]))
  line((bx + 0.5, 1.0), (bx + 4.6, 1.0), stroke: 0.7pt + ink, mark: arrow(ink))
  line((bx + 0.5, 1.0), (bx + 0.5, 4.4), stroke: 0.7pt + ink, mark: arrow(ink))
  content((bx + 4.6, 0.85), anchor: "north-east", text(size: 5.5pt)[资源占用])
  content((bx + 0.4, 4.4), anchor: "south-west", text(size: 5.5pt)[周期数])
  // 散落的设计点，右上角一片是资源超限的
  let pts = (
    (0.9, 3.9), (1.3, 3.4), (1.1, 2.6), (1.7, 2.9), (2.1, 2.3), (1.5, 3.9),
    (2.6, 2.0), (2.2, 3.1), (3.0, 2.4), (2.8, 3.5), (3.4, 2.1), (3.1, 1.7),
    (3.6, 2.7), (1.9, 3.6), (2.4, 2.7), (3.8, 1.9), (0.95, 3.1), (1.6, 2.3),
  )
  for (dx, dy) in pts {
    circle((bx + 0.5 + dx, 0.9 + dy), radius: 0.055, fill: luma(190), stroke: none)
  }
  let front = ((0.9, 3.1), (1.2, 2.5), (1.7, 2.1), (2.4, 1.75), (3.3, 1.55), (4.0, 1.5))
  for (dx, dy) in front {
    circle((bx + 0.5 + dx, 0.9 + dy), radius: 0.08, fill: accent, stroke: none)
  }
  line(..front.map(((dx, dy)) => (bx + 0.5 + dx, 0.9 + dy)), stroke: 1pt + accent)
  content((bx + 4.5, 2.2), anchor: "east", text(size: 5.5pt, fill: accent.darken(20%))[帕累托前沿])
  rect((bx + 3.6, 3.0), (bx + 4.6, 4.3), fill: warn.lighten(90%), stroke: (dash: "dashed", paint: warn, thickness: 0.5pt))
  content((bx + 4.1, 3.65), text(size: 5.5pt, fill: warn.darken(10%))[资源\ 超限])
})
