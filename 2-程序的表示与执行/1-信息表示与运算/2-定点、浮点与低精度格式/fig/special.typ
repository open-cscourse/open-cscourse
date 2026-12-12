// 阶码的两个保留档位换来五类取值，以及非规格化数填上的那一段空隙。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.8), anchor: "west",
    small[单精度的阶码字段留出两个档位，于是同一个 32 位字能表示五类不同的东西])
  let cols = ("阶码字段 E = 0", "1 ≤ E ≤ 254", "E = 255")
  let cells = (
    ("零，正负各一个", "规格化数，首位补 1", "无穷"),
    ("非规格化数，首位补 0", "规格化数，首位补 1", "非数"),
  )
  let rowlab = ("尾数字段 T = 0", "尾数字段 T ≠ 0")
  for c in range(0, 3) {
    content((2.4 + c * 2.7 + 1.25, 4.3), align(center, small(cols.at(c))))
  }
  for r in range(0, 2) {
    let y = 3.55 - r * 0.5
    content((2.3, y + 0.21), anchor: "east", small(rowlab.at(r)))
    for c in range(0, 3) {
      let hot = (r == 1 and c == 0) or c == 2
      rect((2.4 + c * 2.7, y), (2.4 + c * 2.7 + 2.5, y + 0.42), radius: 0.04,
        stroke: 0.6pt + (if hot { accent } else { ink }),
        fill: if hot { accent.lighten(88%) } else { grey })
      content((2.4 + c * 2.7 + 1.25, y + 0.21), align(center, small(cells.at(r).at(c))))
    }
  }

  // 零附近：非规格化数把最小规格化数以下的那一段均匀填满
  content((0, 2.72), anchor: "west", small[零与最小规格化数之间的那一段，由非规格化数均匀填满])
  let ax = 2.6
  let aw = 6.4
  for (k, (lab, sub)) in ((0, ("有非规格化数", true)), (1, ("冲零以后", false))).map(p => p) {
    let y = 1.95 - k * 0.95
    content((ax - 0.15, y), anchor: "east", small(lab))
    line((ax, y), (ax + aw + 0.4, y), mark: arrow(ink), stroke: 0.7pt + ink)
    circle((ax, y), radius: 0.06, fill: ink, stroke: none)
    content((ax, y - 0.16), anchor: "north", small[0])
    if sub {
      for i in range(1, 9) {
        line((ax + i * aw / 16, y), (ax + i * aw / 16, y + 0.2), stroke: 0.5pt + accent)
      }
      content((ax + aw / 4, y + 0.26), anchor: "south", small(text(fill: accent)[非规格化数，等距])) }
    else {
      content((ax + aw / 4, y + 0.14), anchor: "south",
        small(text(fill: warn)[这一段全部变成零])) }
    line((ax + aw / 2, y - 0.08), (ax + aw / 2, y + 0.2), stroke: 1pt + ink)
    content((ax + aw / 2, y - 0.16), anchor: "north", small[最小规格化数])
    for i in range(1, 9) {
      line((ax + aw / 2 + i * aw / 16, y), (ax + aw / 2 + i * aw / 16, y + 0.2), stroke: 0.5pt + ink)
    }
    if sub { content((ax + aw * 0.78, y + 0.26), anchor: "south", small[规格化数]) }
  }

  content((0, 0.3), anchor: "west",
    small[实测 #sym.space `1.0f/+0.0f` #sym.space 得正无穷、`0.0f/0.0f` #sym.space 得非数、非数与自己比较不相等；])
  content((0, -0.05), anchor: "west",
    small[把 x86 的冲零位打开，两个相邻的最小规格化数仍然不等，相减却得零，减法从此不再可靠])
})
