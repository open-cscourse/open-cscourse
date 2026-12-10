// 指针追逐测得的访问延迟随工作集大小的变化，数据来自 ../code/latency.csv。
#import "common.typ": *
#show: base
#let data = csv("../code/latency.csv").slice(1).map(r => (calc.log(float(r.at(0)), base: 2), float(r.at(1))))
#canvas(length: 0.6cm, {
  import draw: *
  let X(lg) = (lg - 12) * 1.15          // 横轴：工作集大小的以 2 为底的对数，从 4 KiB 到 256 MiB
  let Y(ns) = ns * 0.075                // 纵轴：纳秒
  // 网格与坐标轴
  for ns in range(0, 121, step: 20) {
    line((0, Y(ns)), (X(28), Y(ns)), stroke: 0.3pt + luma(215))
    content((-0.2, Y(ns)), small[#ns], anchor: "east")
  }
  let labels = ((12, [4 KiB]), (14, [16 KiB]), (16, [64 KiB]), (18, [256 KiB]), (20, [1 MiB]), (22, [4 MiB]),
    (24, [16 MiB]), (26, [64 MiB]), (28, [256 MiB]))
  for (lg, t) in labels {
    line((X(lg), 0), (X(lg), -0.15), stroke: 0.8pt + ink)
    content((X(lg), -0.3), small(t), anchor: "north")
  }
  line((0, 0), (X(28) + 0.4, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(125)), stroke: 0.9pt + ink, mark: arrow(ink))
  content((-1.6, Y(125)), small[每次访问的时间（ns）], anchor: "south", padding: 0.1)
  content((X(20), -1.5), small[数组大小（对数坐标）], anchor: "north")
  // 本机的缓存容量：32 KiB 的 L1 数据缓存和 256 KiB 的 L2 缓存
  for (lg, t) in ((15, [L1 容量 32 KiB]), (18, [L2 容量 256 KiB])) {
    line((X(lg), 0), (X(lg), Y(122)), stroke: (paint: accent, dash: "dashed", thickness: 0.8pt))
    content((X(lg) + 0.1, Y(116)), text(size: 6.5pt, fill: accent, t), anchor: "west")
  }
  content((X(13.5), Y(8)), text(size: 6.5pt, fill: accent)[约 2.3 ns], anchor: "south")
  content((X(16.8), Y(11)), text(size: 6.5pt, fill: accent)[约 5.8 ns], anchor: "south")
  content((X(25), Y(111)), text(size: 6.5pt, fill: accent)[约 107 ns], anchor: "south")
  // 测量点
  line(..data.map(((lg, ns)) => (X(lg), Y(ns))), stroke: 1pt + ink)
  for (lg, ns) in data { circle((X(lg), Y(ns)), radius: 0.12, fill: accent, stroke: none) }
})
