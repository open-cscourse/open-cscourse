// 第 8 步：两个核的读都先于对方的写进入缓存，结果 r1 = r2 = 0。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let X(t) = t * 1.15
  let ev(row, a, b, body, new: false) = {
    let y = if row == 0 { 5.0 } else { 1.6 }
    rect((X(a), y), (X(b), y + 1.3), radius: 0.1, stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(78%) } else { grey })
    content(((X(a) + X(b)) / 2, y + 0.65), small(body))
  }
  content((-0.3, 5.65), [核 0], anchor: "east"); content((-0.3, 2.25), [核 1], anchor: "east")
  ev(0, 0, 3, [x = 1 进入缓冲]); ev(0, 3.2, 6, [r1 = y 得到 0]); ev(0, 8, 11, [x = 1 进入缓存], new: true)
  ev(1, 0.5, 3.5, [y = 1 进入缓冲]); ev(1, 3.7, 6.5, [r2 = x 得到 0]); ev(1, 8.5, 11.5, [y = 1 进入缓存], new: true)
  line((X(6.6), 7.2), (X(6.6), 1.0), stroke: (paint: accent, dash: "dashed", thickness: 0.8pt))
  content((X(6.6), 7.4), text(size: 6.5pt, fill: accent)[两次读都已完成，两个写都还没有进入缓存], anchor: "south")
  line((0, 0.3), (X(12.2), 0.3), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(6), 0), small[时间], anchor: "north")
})
