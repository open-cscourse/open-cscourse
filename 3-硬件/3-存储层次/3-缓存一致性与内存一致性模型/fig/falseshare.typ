// 第 4 步：伪共享。两个计数器在同一个缓存块里时，块在两个核的缓存之间来回传递。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  // 一个缓存块：8 个 8 字节的槽，names 里给出放着计数器的槽和计数器的名字
  let blk(x, y, names) = {
    for i in range(8) {
      let nm = names.find(p => p.at(0) == i)
      rect((x + i * 1.1, y), (x + i * 1.1 + 1.1, y + 1.1), stroke: 0.7pt + if nm != none { accent } else { ink },
        fill: if nm != none { accent.lighten(75%) } else { white })
      if nm != none { content((x + i * 1.1 + 0.55, y + 0.55), text(size: 7pt, weight: "bold", nm.at(1))) }
    }
  }
  unit(draw, (0, 8), (6, 9.6), [核 0 的线程递增 a])
  unit(draw, (9, 8), (15, 9.6), [核 1 的线程递增 b])
  rect((0, 4.3), (6, 7), radius: 0.15, stroke: 1pt + ink, fill: grey)
  rect((9, 4.3), (15, 7), radius: 0.15, stroke: 1pt + ink, fill: grey)
  content((3, 6.6), small[核 0 的缓存]); content((12, 6.6), small[核 1 的缓存])
  rect((0.4, 4.5), (5.6, 5.9), stroke: 0.8pt + accent, fill: accent.lighten(85%))
  content((3, 5.2), small[同一个块])
  rect((9.4, 4.5), (14.6, 5.9), stroke: 0.8pt + accent, fill: accent.lighten(85%))
  content((12, 5.2), small[同一个块])
  line((3, 8), (3, 7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((12, 8), (12, 7), stroke: 0.9pt + ink, mark: arrow(ink))
  line((6, 5.6), (9, 5.6), stroke: w, mark: arrow(accent))
  line((9, 4.9), (6, 4.9), stroke: w, mark: arrow(accent))
  content((7.5, 6.15), text(size: 6.5pt, fill: accent)[块来回传递], anchor: "south")
  content((7.5, 3.9), text(size: 6.5pt, fill: accent)[每次写都要先作废对方的副本], anchor: "north")
  // 内存里的布局
  content((0.2, 1.7), small[两个计数器相邻，在同一个缓存块里], anchor: "west")
  blk(0.5, 0.4, ((0, [a]), (1, [b])))
  content((0.2, -1.1), small[两个计数器相隔 64 字节，在不同的缓存块里], anchor: "west")
  blk(0.5, -2.4, ((0, [a]),))
  blk(9.8, -2.4, ((0, [b]),))
})
