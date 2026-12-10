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

// 与阵列：每个乘积项一个门，输入线是竖直的总线，原变量和反变量各一条。
// vars 是输入的名字；terms 的每一项是一个门所取的文字，形如 ((变量序号, 是否取反), ...)；kind 是这些门的类型。
// 返回每一行的门的位置，由调用者按同样的公式计算：第 i 行在 (gx, row0 - i * 1.4)。
#let plane-gx(nv) = 1.5 * nv + 1.0
#let plane(vars, terms, kind, col: accent, row0: -3.3) = {
  let nv = vars.len()
  let bx(j) = 0.6 + 1.5 * j
  let nbx(j) = bx(j) + 0.6
  let gx = plane-gx(nv)
  let need = range(nv).map(j => terms.any(t => t.any(l => l.at(0) == j and l.at(1))))
  let ys = ()
  for (i, t) in terms.enumerate() { for (k, l) in t.enumerate() { ys.push(row0 - i * 1.4 + pin-ys(t.len()).at(k)) } }
  let ybot = calc.min(..ys, -2.0)
  for j in range(nv) {
    lab((bx(j), 0.25), vars.at(j), col: col, anchor: "south")
    wire(col, (bx(j), 0.25), (bx(j), ybot))
    if need.at(j) {
      // 垂直放置的反相器：三角形尖朝下，输入在上，输出在下
      let x = nbx(j)
      draw.line((x - 0.3, -0.8), (x + 0.3, -0.8), (x, -1.45), close: true, fill: white, stroke: 1.1pt + col)
      draw.circle((x, -1.55), radius: 0.1, fill: white, stroke: 1.1pt + col)
      wire(col, (bx(j), -0.8), (x, -0.8)); dot((bx(j), -0.8), col)
      wire(col, (x, -1.65), (x, ybot))
    }
  }
  for (i, t) in terms.enumerate() {
    let p = (gx, row0 - i * 1.4)
    gate(kind, p, n: t.len(), col: col)
    for (k, l) in t.enumerate() {
      let y = gin(p, k, t.len()).at(1)
      let x = if l.at(1) { nbx(l.at(0)) } else { bx(l.at(0)) }
      wire(col, (x, y), (gx, y)); dot((x, y), col)
    }
  }
}

// 把若干个门的输出汇到下一个门 q 的输入端。outs 是各门的输出点，错开竖线的位置以避免交叉。
#let gather(col, outs, q, xbase) = {
  let n = outs.len()
  let mid = (n - 1) / 2
  for (i, o) in outs.enumerate() {
    link(col, o, q, i, n, xbase + 0.35 * calc.abs(i - mid))
  }
}
