// 第 9 步：在真实机器上运行 SB 石蕊测试。每种写法各测五次，每次 40 万轮，每根柱是一次测量里
// r1 = r2 = 0 出现的次数。数据来自 ../code/sb.csv。
#import "common.typ": *
#show: base
#let rows = csv("../code/sb.csv").slice(1)
#let names = (("relaxed", [宽松的原子操作]), ("fence", [中间加屏障]), ("seq_cst", [顺序一致的原子操作]))
#canvas(length: 0.75cm, {
  import draw: *
  let G(i) = 0.8 + i * 7.6                 // 每组的起点
  let Y(n) = n * 0.0016
  for n in range(0, 6001, step: 1000) {
    line((0, Y(n)), (G(2) + 6.8, Y(n)), stroke: 0.3pt + luma(215))
    content((-0.2, Y(n)), small[#n], anchor: "east")
  }
  line((0, 0), (G(2) + 7, 0), stroke: 0.9pt + ink)
  line((0, 0), (0, Y(6600)), stroke: 0.9pt + ink, mark: arrow(ink))
  content((-1.0, Y(6600)), small[每 40 万轮里 r1 = r2 = 0 的次数], anchor: "south", padding: 0.1)
  for (i, (key, label)) in names.enumerate() {
    let vals = rows.filter(r => r.at(0) == key).map(r => int(r.at(3)))
    for (j, v) in vals.enumerate() {
      let x = G(i) + j * 1.3
      if v > 0 { rect((x, 0), (x + 1.0, Y(v)), stroke: none, fill: accent) }
      content((x + 0.5, Y(v) + 0.1), small[#v], anchor: "south")
    }
    content((G(i) + 3.0, -0.2), small(label), anchor: "north")
    content((G(i) + 3.0, -1.0), small[五次共 #vals.sum() 次], anchor: "north")
  }
})
