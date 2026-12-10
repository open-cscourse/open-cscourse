// 四位桶形移位器（右移）：两级二选一选择器，第 k 级由移位量的第 k 位控制，把数据右移 2 的 k 次方位。
// 选择器用黑色（上一小节已有），新加的是把它们连成对数级的连线和移位量，用蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let ry(i) = 1.7 * i              // 第 i 位所在行的高度，最高位在最上面
  let X = (3.8, 9.6)               // 两级选择器的左边缘
  for i in range(4) { lab((0.0, ry(i) + 0.25), [$x_#i$], col: ink, anchor: "east") }
  for k in range(2) {
    let x0 = X.at(k)
    let d = calc.pow(2, k)
    for i in range(4) {
      let y = ry(i)
      rect((x0, y - 0.65), (x0 + 1.2, y + 0.65), stroke: 1.1pt + ink, fill: white)
      lab((x0 + 0.6, y), [选择], col: ink, anchor: "center", size: 7pt)
      // 输入 0（上）：同一位原样送来
      wire(ink, (if k == 0 { 0.1 } else { X.at(0) + 1.2 }, y + 0.25), (x0, y + 0.25))
      // 输入 1（下）：从高 d 位的那一行引下来；最高的 d 行没有这样的位，改接补位 f
      if i + d <= 3 {
        let xv = x0 - 0.6 - 0.5 * calc.rem(i, 2)
        wire(c, (xv, ry(i + d) + 0.25), (xv, y - 0.25), (x0, y - 0.25))
        dot((xv, ry(i + d) + 0.25), c)
      } else {
        wire(c, (x0 - 0.5, y - 0.25), (x0, y - 0.25))
        lab((x0 - 0.5, y - 0.25), [$f$], col: c, anchor: "east", size: 7.5pt)
      }
      // 选择信号：竖直的线在选择器右侧，用横线接进每个选择器
      wire(c, (x0 + 1.2, y - 0.4), (x0 + 1.9, y - 0.4)); dot((x0 + 1.9, y - 0.4), c)
    }
    wire(c, (x0 + 1.9, -1.2), (x0 + 1.9, ry(3) - 0.4))
    lab((x0 + 1.9, -1.25), [$s_#k$], col: c, anchor: "north")
    lab((x0 + 0.6, ry(3) + 0.8), [右移 #d 位], col: c, anchor: "south", size: 7pt)
  }
  for i in range(4) {
    wire(ink, (X.at(1) + 1.2, ry(i) + 0.25), (X.at(1) + 2.6, ry(i) + 0.25))
    lab((X.at(1) + 2.7, ry(i) + 0.25), [$y_#i$], col: ink)
  }
})
