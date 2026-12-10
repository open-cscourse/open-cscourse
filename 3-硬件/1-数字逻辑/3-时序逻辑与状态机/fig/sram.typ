// SRAM。v=cell：6 管存储单元，两个交叉耦合的反相器记住一位，两个存取晶体管由字线控制，把它接到位线上；
// v=array：由单元排成的阵列，行译码器选中一根字线，位线上的读出放大器把这一行的内容读出来。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "cell")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

// 向左指的反相器：底边在 bx，尖端在 bx - 1.0，小圆圈在尖端的左边，输出在 bx - 1.3
#let linv(bx, y, col) = {
  draw.line((bx, y + H), (bx - 1.0, y), (bx, y - H), close: true, fill: white, stroke: 1.1pt + col)
  draw.circle((bx - 1.1, y), radius: 0.1, fill: white, stroke: 1.1pt + col)
}

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  if v == "cell" {
    // 存储的一位：上面的反相器向右，下面的向左，首尾相接
    gate("not", (2.0, 1.4), n: 1, col: a)
    linv(5.2, -1.4, a)
    // q 点在 (5.2, 1.4)，q 的反相在 (1.0, 0)
    wire(a, (3.3, 1.4), (5.2, 1.4), (5.2, -1.4)); dot((5.2, 1.4), a)
    wire(a, (3.9, -1.4), (1.0, -1.4), (1.0, 1.4), (2.0, 1.4)); dot((1.0, 0.0), a)
    // 存取晶体管：用带栅极的开关表示，栅极接字线 WL
    let acc(x, y) = {
      rect((x - 0.5, y - 0.3), (x + 0.5, y + 0.3), stroke: 1.1pt + a, fill: white)
      lab((x, y), [N], col: a, anchor: "center", size: 6.5pt)
      wire(a, (x, y + 0.3), (x, 3.4))
      dot((x, 3.4), a)
    }
    // 左边的存取晶体管把 q 的反相接到位线 BLb，右边的把 q 接到位线 BL
    wire(a, (1.0, 0), (-0.3, 0)); acc(-0.8, 0); wire(a, (-1.3, 0), (-2.0, 0))
    wire(a, (-2.0, 3.4), (-2.0, -2.4)); lab((-2.0, -2.5), [$overline("BL")$], col: a, anchor: "north")
    wire(a, (5.2, 0), (6.5, 0)); acc(7.0, 0); wire(a, (7.5, 0), (8.2, 0)); dot((5.2, 0), a)
    wire(a, (8.2, 3.4), (8.2, -2.4)); lab((8.2, -2.5), [$"BL"$], col: a, anchor: "north")
    wire(a, (-0.8, 3.4), (7.0, 3.4)); lab((3.0, 3.55), [字线 WL], col: a, anchor: "south")
    lab((3.1, -0.2), [两个反相器首尾相接，存一位], col: a, anchor: "north", size: 6.5pt)
  } else {
    // 阵列：3 行 2 列，每个单元一对位线
    let cw = 3.0; let rh = 1.9
    for r in range(3) {
      let y = -r * rh
      wire(a, (-0.8, y + 0.6), (2 * cw - 0.3, y + 0.6))
      lab((2 * cw - 0.2, y + 0.6), [WL#r], col: a, size: 6.5pt)
      for c in range(2) {
        let x = c * cw
        rect((x + 0.3, y - 0.5), (x + cw - 0.6, y + 0.4), stroke: 1.1pt + a, fill: white)
        lab((x + (cw - 0.3) / 2 + 0.0, y - 0.05), [单元], col: a, anchor: "center", size: 6.5pt)
      }
    }
    // 位线：每列一对，竖直穿过该列所有的单元
    for c in range(2) {
      let x = c * cw
      for (dx, nm) in ((0.55, $overline("BL")$), (cw - 0.85, $"BL"$)) {
        wire(a, (x + dx, 0.9), (x + dx, -2 * rh - 1.0))
        if c == 0 { lab((x + dx, 0.95), nm, col: a, anchor: "south", size: 6.5pt) }
      }
    }
    // 行译码器
    rect((-3.4, -2 * rh - 0.4), (-1.8, 1.2), stroke: 1.1pt + a, fill: white)
    lab((-2.6, -rh + 0.0), [行译码器], col: a, anchor: "center", size: 7pt)
    for r in range(3) { wire(a, (-1.8, -r * rh + 0.6), (-0.8, -r * rh + 0.6)) }
    wire(a, (-2.6, 1.2), (-2.6, 1.9)); lab((-2.6, 2.0), [行地址], col: a, anchor: "south", size: 7pt)
    // 读出放大器
    rect((-0.2, -2 * rh - 2.1), (2 * cw - 0.3, -2 * rh - 1.0), stroke: 1.1pt + a, fill: white)
    lab((cw - 0.25, -2 * rh - 1.55), [读出放大器与列选择], col: a, anchor: "center", size: 7pt)
    wire(a, (cw - 0.25, -2 * rh - 2.1), (cw - 0.25, -2 * rh - 2.8)); lab((cw - 0.25, -2 * rh - 2.9), [读出的数据], col: a, anchor: "north", size: 7pt)
  }
})
