// CMOS 反相器、与非门、或非门的晶体管级电路。用法：
//   typst compile --root <仓库根> --input g=nand cmos.typ cmos-nand.svg
// g 取 inv、nand、nor。蓝色表示新加的部分：反相器全部是新的，与非门和或非门里新加的是输入 B 一侧的晶体管。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let g = sys.inputs.at("g", default: "nand")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  // 一个 MOS 晶体管，竖直放置。tx 是上下两个端子所在的横坐标，y 是中心的纵坐标，
  // d 为 1 时栅极在左侧，为 -1 时在右侧。pMOS 的栅极上有一个小圆圈，表示低电平导通。
  let fet(kind, tx, y, d: 1, col: ink) = {
    let s = 1.1pt + col
    line((tx, y + 0.8), (tx, y + 0.45), (tx - 0.4 * d, y + 0.45), (tx - 0.4 * d, y - 0.45), (tx, y - 0.45), (tx, y - 0.8), stroke: s)
    line((tx - 0.65 * d, y + 0.4), (tx - 0.65 * d, y - 0.4), stroke: s)
    if kind == "p" {
      circle((tx - 0.75 * d, y), radius: 0.1, fill: white, stroke: s)
      line((tx - 0.85 * d, y), (tx - 1.4 * d, y), stroke: s)
    } else {
      line((tx - 0.65 * d, y), (tx - 1.4 * d, y), stroke: s)
    }
  }
  let wire(col, ..pts) = line(..pts, stroke: 1.1pt + col)
  let dot(p, col) = circle(p, radius: 0.08, fill: col, stroke: none)
  let vdd(x0, x1, y) = {
    line((x0 - 0.3, y), (x1 + 0.3, y), stroke: 1.6pt + ink)
    content(((x0 + x1) / 2, y + 0.1), anchor: "south", [Vdd])
  }
  let gnd(x0, x1, y) = {
    let x = (x0 + x1) / 2
    line((x0, y), (x1, y), stroke: 1.1pt + ink)
    line((x, y), (x, y - 0.25), stroke: 1.1pt + ink)
    for (i, w) in (0.5, 0.32, 0.14).enumerate() { line((x - w, y - 0.25 - i * 0.12), (x + w, y - 0.25 - i * 0.12), stroke: 1.1pt + ink) }
    content((x + 0.7, y - 0.3), anchor: "west", [GND])
  }
  let lab(p, body, col: ink, anchor: "west") = content(p, text(size: 7pt, fill: col, body), anchor: anchor)

  if g == "inv" {
    let c = accent
    fet("p", 1.4, 4.3, col: c)
    fet("n", 1.4, 1.9, col: c)
    wire(c, (1.4, 5.1), (1.4, 6.0)); vdd(1.4, 1.4, 6.0)
    wire(c, (1.4, 3.5), (1.4, 2.7))
    wire(c, (1.4, 3.1), (3.0, 3.1)); dot((1.4, 3.1), c); lab((3.1, 3.1), [Y], col: c)
    wire(c, (0, 1.9), (0, 4.3)); dot((0, 3.1), c)
    wire(c, (-0.8, 3.1), (0, 3.1)); lab((-0.9, 3.1), [A], col: c, anchor: "east")
    wire(c, (1.4, 1.1), (1.4, 0.3)); gnd(1.4, 1.4, 0.3)
    lab((2.3, 4.3), [pMOS：A 为 0 时导通]); lab((2.3, 1.9), [nMOS：A 为 1 时导通])
  } else {
    // 公共部分：A 一侧的晶体管、电源与地。B 一侧的晶体管、连线和输入 B 用蓝色。
    let nand = g == "nand"
    let bx = 5.8                                   // 输入 B 的竖直连线
    wire(ink, (0, if nand { 2.9 } else { 1.2 }), (0, 5.2))
    wire(ink, (-0.8, 4.0), (0, 4.0)); dot((0, 4.0), ink); lab((-0.9, 4.0), [A], anchor: "east")
    if nand {
      // 上拉：两个 pMOS 并联；下拉：两个 nMOS 串联
      fet("p", 1.4, 5.2); fet("p", 4.0, 5.2, d: -1, col: accent)
      wire(ink, (1.4, 6.0), (1.4, 6.6)); wire(accent, (4.0, 6.0), (4.0, 6.6)); vdd(1.4, 4.0, 6.6)
      wire(ink, (1.4, 4.4), (1.4, 3.7))
      wire(accent, (4.0, 4.4), (4.0, 3.9)); wire(accent, (1.4, 3.9), (4.0, 3.9)); dot((1.4, 3.9), ink)
      wire(ink, (4.0, 3.9), (4.9, 3.9)); lab((5.0, 3.9), [Y])
      fet("n", 1.4, 2.9)
      fet("n", 1.4, 1.3, d: -1, col: accent)
      wire(ink, (1.4, 2.1), (1.4, 2.1))
      wire(ink, (1.4, 0.5), (1.4, 0.0)); gnd(1.4, 1.4, 0.0)
      wire(accent, (5.4, 5.2), (bx, 5.2)); wire(accent, (2.8, 1.3), (bx, 1.3)); wire(accent, (bx, 1.3), (bx, 5.2))
      dot((bx, 3.0), accent); wire(accent, (bx, 3.0), (bx + 0.8, 3.0)); lab((bx + 0.9, 3.0), [B], col: accent)
    } else {
      // 上拉：两个 pMOS 串联；下拉：两个 nMOS 并联
      fet("p", 1.4, 5.2)
      fet("p", 1.4, 3.6, d: -1, col: accent)
      wire(ink, (1.4, 6.0), (1.4, 6.6)); vdd(1.4, 1.4, 6.6)
      wire(ink, (1.4, 2.8), (1.4, 2.0)); dot((1.4, 2.4), ink)
      fet("n", 1.4, 1.2); fet("n", 4.0, 1.2, d: -1, col: accent)
      wire(accent, (1.4, 2.4), (4.0, 2.4)); wire(accent, (4.0, 2.0), (4.0, 2.4))
      wire(ink, (4.0, 2.4), (4.9, 2.4)); lab((5.0, 2.4), [Y])
      wire(ink, (1.4, 0.4), (1.4, -0.2)); wire(accent, (4.0, 0.4), (4.0, -0.2)); gnd(1.4, 4.0, -0.2)
      wire(accent, (2.8, 3.6), (bx, 3.6)); wire(accent, (5.4, 1.2), (bx, 1.2)); wire(accent, (bx, 1.2), (bx, 3.6))
      dot((bx, 2.8), accent); wire(accent, (bx, 2.8), (bx + 0.8, 2.8)); lab((bx + 0.9, 2.8), [B], col: accent)
    }
  }
})
