// 第 4 步：在真实机器上，两个计数器相隔不同距离时每次递增的时间，数据来自 ../code/falseshare.csv。
#import "common.typ": *
#show: base
#let data = csv("../code/falseshare.csv").slice(1).map(r => (int(r.at(0)), float(r.at(1))))
#canvas(length: 0.75cm, {
  import draw: *
  let n = data.len()
  let X(i) = 1.4 + i * 1.9
  let Y(ns) = ns * 0.17
  for ns in range(0, 41, step: 10) {
    line((0, Y(ns)), (X(n - 1) + 1.2, Y(ns)), stroke: 0.3pt + luma(215))
    content((-0.2, Y(ns)), small[#ns], anchor: "east")
  }
  line((0, 0), (X(n - 1) + 1.4, 0), stroke: 0.9pt + ink)
  line((0, 0), (0, Y(43)), stroke: 0.9pt + ink, mark: arrow(ink))
  content((-1.4, Y(43)), small[每次递增的时间（ns）], anchor: "south", padding: 0.1)
  for (i, (d, ns)) in data.enumerate() {
    let same = d < 64
    rect((X(i) - 0.65, 0), (X(i) + 0.65, Y(ns)), stroke: none, fill: if same { accent } else { luma(150) })
    content((X(i), Y(ns) + 0.1), small[#calc.round(ns, digits: 1)], anchor: "south")
    content((X(i), -0.2), small[#d], anchor: "north")
  }
  content((X((n - 1) / 2), -1.3), small[两个计数器的间距（字节）], anchor: "north")
  content((X(1.5), Y(40)), text(size: 6.5pt, fill: accent)[同一个块], anchor: "south")
  content((X(4.5), Y(40)), text(size: 6.5pt, fill: luma(90))[不同的块], anchor: "south")
})
