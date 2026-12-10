// 状态图的画法。状态是圆，转移是两个状态之间的箭头，互为反向的两条转移各向一侧错开，标签放在箭头外侧。
#import "common.typ": *
#let R = 1.0                               // 状态圆的半径
#let vsub(a, b) = (a.at(0) - b.at(0), a.at(1) - b.at(1))
#let vadd(a, b) = (a.at(0) + b.at(0), a.at(1) + b.at(1))
#let vmul(a, k) = (a.at(0) * k, a.at(1) * k)
#let vlen(a) = calc.sqrt(a.at(0) * a.at(0) + a.at(1) * a.at(1))
#let state(draw, p, name, new: true) = {
  import draw: *
  circle(p, radius: R, stroke: 1.2pt + if new { accent } else { ink },
    fill: if new { accent.lighten(85%) } else { grey })
  content(p, text(size: 11pt, weight: "bold", name))
}
// 标签相对于锚点的位置：标签在箭头的哪一侧，就让标签的相反一侧贴着箭头
#let dir-anchor(v) = {
  if calc.abs(v.at(0)) > calc.abs(v.at(1)) * 0.6 { if v.at(0) > 0 { "west" } else { "east" } }
  else if v.at(1) > 0 { "south" } else { "north" }
}
// 从 a 到 b 的一条转移。side 为 1 或 -1，决定箭头向行进方向的左侧还是右侧错开；lab 是标签，
// along 控制标签沿箭头的位置（0 到 1），gap 是标签离箭头的距离。
#let edge(draw, a, b, lab, side: 1, along: 0.5, gap: 0.55, c: ink, dash: none, off: 0.32, lw: 0.9pt) = {
  import draw: *
  let d = vsub(b, a)
  let u = vmul(d, 1 / vlen(d))
  let n = (-u.at(1), u.at(0))
  let sh = vmul(n, side * off)
  let p0 = vadd(vadd(a, sh), vmul(u, calc.sqrt(R * R - off * off)))
  let p1 = vadd(vadd(b, sh), vmul(u, -calc.sqrt(R * R - off * off)))
  line(p0, p1, stroke: (paint: c, thickness: lw, dash: dash), mark: arrow(c))
  let sn = vmul(n, side)
  let m = vadd(vadd(p0, vmul(vsub(p1, p0), along)), vmul(sn, 0.3))
  content(m, text(size: 8.5pt, fill: c, lab), anchor: dir-anchor(sn))
}
// 状态自己到自己的转移：在状态外画一个环，标签放在环外
#let loop(draw, p, dir, lab, c: ink, dash: none) = {
  import draw: *
  let u = dir
  let n = (-u.at(1), u.at(0))
  let s = vadd(p, vadd(vmul(u, 0.95), vmul(n, -0.35)))
  let e = vadd(p, vadd(vmul(u, 0.95), vmul(n, 0.35)))
  let tip = vadd(p, vmul(u, 2.6))
  bezier(s, e, vadd(tip, vmul(n, -1.0)), vadd(tip, vmul(n, 1.0)), stroke: (paint: c, thickness: 0.9pt, dash: dash),
    mark: arrow(c))
  content(vadd(p, vmul(u, 2.5)), text(size: 8.5pt, fill: c, lab), anchor: dir-anchor(u))
}
