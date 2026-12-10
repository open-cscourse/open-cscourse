// 第 3 步：目录协议。每个核的缓存通过互连网络与主存和目录相连，目录为主存里的每个块记录哪些核有副本。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let X(i) = i * 5.2
  // 四个核和各自的缓存，缓存里放着的块
  let held = ((), ([A 共享],), ([A 共享],), ([B 已修改],))
  for i in range(4) {
    unit(draw, (X(i), 10.6), (X(i) + 4.2, 11.9), [核 #i])
    rect((X(i), 6.9), (X(i) + 4.2, 9.2), radius: 0.12, stroke: 0.9pt + ink, fill: grey)
    content((X(i) + 2.1, 8.8), small[缓存])
    for b in held.at(i) {
      rect((X(i) + 0.4, 7.1), (X(i) + 3.8, 8.1), stroke: 0.7pt + ink, fill: white)
      content((X(i) + 2.1, 7.6), small(b))
    }
    line((X(i) + 2.1, 10.6), (X(i) + 2.1, 9.2), stroke: 0.8pt + ink, mark: arrow(ink))
    line((X(i) + 2.1, 6.9), (X(i) + 2.1, 5.2), stroke: 0.8pt + ink)
  }
  // 互连网络
  line((1, 5.2), (X(3) + 3.2, 5.2), stroke: 3pt + luma(150))
  content((X(3) + 3.6, 5.2), small[互连网络], anchor: "west")
  line((X(1.5) + 2.1, 5.2), (X(1.5) + 2.1, 4.6), stroke: 0.9pt + ink)
  // 目录：每个块一项，包含脏位和每个核一位的共享者位向量
  rect((1.6, -1.7), (X(3) + 2.6, 4.6), radius: 0.15, stroke: 1.2pt + accent, fill: accent.lighten(92%))
  content((X(1.5) + 2.1, 4.1), text(weight: "bold", fill: accent)[目录（与主存在一起，每个块一项）])
  let cw = 1.0
  let hdr(x, y, body) = content((x, y), small(body))
  hdr(4.2, 3.0, [块]); hdr(8.2, 3.0, [脏位]); hdr(14.6, 3.0, [共享者位向量，第 i 位为 1 表示核 i 有副本])
  let entries = (([A], 0, (0, 1, 1, 0)), ([B], 1, (0, 0, 0, 1)), ([C], 0, (0, 0, 0, 0)))
  for (k, (nm, d, bits)) in entries.enumerate() {
    let y = 0.9 - k * 1.2
    rect((3.4, y), (5.0, y + 1.0), stroke: 0.7pt + ink, fill: white)
    content((4.2, y + 0.5), nm)
    rect((7.4, y), (9.0, y + 1.0), stroke: 0.9pt + accent, fill: accent.lighten(80%))
    content((8.2, y + 0.5), [#d])
    for (i, bit) in bits.enumerate() {
      rect((11.4 + i * 1.4, y), (11.4 + i * 1.4 + 1.4, y + 1.0), stroke: 0.9pt + accent,
        fill: if bit == 1 { accent.lighten(55%) } else { accent.lighten(88%) })
      content((11.4 + i * 1.4 + 0.7, y + 0.5), [#bit])
    }
  }
  for i in range(4) { content((11.4 + i * 1.4 + 0.7, 2.35), text(size: 6pt, fill: luma(90))[核 #i]) }
})
