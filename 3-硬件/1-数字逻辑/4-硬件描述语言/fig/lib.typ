// 逻辑门符号和几个共用的画图函数，供本目录的 .typ 文件引用。
// 一个门的参考点 p 是它左边缘的中心。输入端在 p 的左侧边缘上，输出端在右侧。
#import "@preview/cetz:0.5.3": draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let H = 0.55

#let qb(p0, p1, p2, t) = (
  (1 - t) * (1 - t) * p0.at(0) + 2 * t * (1 - t) * p1.at(0) + t * t * p2.at(0),
  (1 - t) * (1 - t) * p0.at(1) + 2 * t * (1 - t) * p1.at(1) + t * t * p2.at(1))
#let curve(p0, p1, p2) = range(0, 13).map(k => qb(p0, p1, p2, k / 12))

#let body(kind) = if kind in ("and", "nand") {
  ((0, H), (0.55, H)) + range(1, 12).map(k => (0.55 + H * calc.cos(90deg - k * 15deg), H * calc.sin(90deg - k * 15deg))) + ((0.55, -H), (0, -H))
} else if kind in ("or", "nor") {
  curve((0, H), (0.65, H), (1.1, 0)) + curve((1.1, 0), (0.65, -H), (0, -H)).slice(1) + curve((0, -H), (0.3, 0), (0, H)).slice(1)
} else {
  ((0, H), (1.0, 0), (0, -H))      // 反相器：三角形
}

#let pin-ys(n) = ((0,), (0.3, -0.3), (0.4, 0, -0.4), (0.45, 0.15, -0.15, -0.45)).at(n - 1)
#let inverting(kind) = kind in ("nand", "nor", "not")
#let gin(p, i, n) = (p.at(0), p.at(1) + pin-ys(n).at(i))
#let gout(p, kind) = (p.at(0) + if inverting(kind) { 1.3 } else { 1.1 }, p.at(1))

// 画一个门。kind 取 nand、nor、not、and、or；n 是输入端数。
#let gate(kind, p, n: 2, col: ink) = {
  let s = 1.1pt + col
  draw.line(..body(kind).map(q => (p.at(0) + q.at(0), p.at(1) + q.at(1))), close: true, fill: white, stroke: s)
  if inverting(kind) {
    let tip = if kind == "not" { 1.0 } else { 1.1 }
    draw.circle((p.at(0) + tip + 0.1, p.at(1)), radius: 0.1, fill: white, stroke: s)
  }
  if kind in ("or", "nor") {
    for y in pin-ys(n) { draw.line((p.at(0), p.at(1) + y), (p.at(0) + 0.14, p.at(1) + y), stroke: s) }
  }
}
#let wire(col, ..pts) = draw.line(..pts, stroke: 1.1pt + col)
#let dot(p, col) = draw.circle(p, radius: 0.08, fill: col, stroke: none)
#let lab(p, body, col: ink, anchor: "west", size: 7.5pt) = draw.content(p, text(size: size, fill: col, body), anchor: anchor, padding: 0.06)

// 把门的输出 from 用折线接到门 q 的第 i 个输入端：先横走到竖线 xv，再竖直走到输入端的高度，再横走进去。
#let link(col, from, q, i, n, xv) = {
  let t = gin(q, i, n)
  if from.at(1) == t.at(1) { wire(col, from, t) } else { wire(col, from, (xv, from.at(1)), (xv, t.at(1)), t) }
}


// 以下是本小节的框图共用的函数。
#let grey = luma(235)
#let mono(body, size: 6.5pt) = text(font: ("Fira Mono", "Noto Sans CJK SC"), size: size, body)
#let setup(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
  body
}
// 带圆角的方框，a、b 是对角点；dash 为 true 时画成虚线。
#let blk(a, b, body, col: ink, fill: white, dash: false, w: 1.1pt) = {
  draw.rect(a, b, radius: 0.12, stroke: (paint: col, thickness: w, dash: if dash { "dashed" } else { none }), fill: fill)
  draw.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), align(center, body))
}
// 带箭头的折线
#let arr(col, ..pts) = draw.line(..pts, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.6))
// 多路选择器的梯形：中心在 (x, y)，高 h，窄边朝右
#let muxs(p, h, col: ink, fill: white) = {
  let (x, y) = p
  draw.line((x - 0.3, y + h / 2), (x + 0.3, y + h / 2 - 0.35), (x + 0.3, y - h / 2 + 0.35), (x - 0.3, y - h / 2),
    close: true, stroke: 1.1pt + col, fill: fill)
}
