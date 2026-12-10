// 重命名：重命名表 RAT、物理寄存器堆与空闲表。蓝色是这一步新加入的三个部件和指令到它们的箭头。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let before = ("lw x10,0(x0)", "mul x1,x10,x10", "addi x2,x1,1", "lw x11,4(x0)", "mul x1,x11,x11", "addi x3,x1,2")
#let after = ("lw p32,0(p0)", "mul p33,p32,p32", "addi p34,p33,1", "lw p35,4(p0)", "mul p36,p35,p35", "addi p37,p36,2")
#let rat = (("x0", "p0", none), ("x1", "p36", "p1"), ("x2", "p34", "p2"), ("x3", "p37", "p3"), ("x10", "p32", "p10"), ("x11", "p35", "p11"))

#canvas(length: 0.6cm, {
  import draw: *
  let P = 1.05                       // 行距
  let Y(i) = -i * P
  let arr(..pts) = line(..pts, stroke: 1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  let sm(p, body, c: ink, anchor: "center") = content(p, text(size: 6.5pt, fill: c, body), anchor: anchor)

  // 左：指令序列重命名前后
  content((1.6, 1.4), text(weight: "bold")[重命名前])
  content((6.9, 1.4), text(weight: "bold")[重命名后])
  rect((-0.3, Y(4) - 0.5), (8.6, Y(4) + 0.5), fill: accent.lighten(88%), stroke: none)
  for i in range(6) {
    content((0, Y(i)), anchor: "west", raw(before.at(i)))
    content((5.0, Y(i)), anchor: "west", raw(after.at(i)))
    line((3.7, Y(i)), (4.7, Y(i)), stroke: 0.7pt + ink, mark: (end: ">", fill: ink, scale: 0.5))
  }

  // 中右：重命名表 RAT
  content((16.3, 2.1), text(weight: "bold", fill: accent)[重命名表 RAT])
  sm((12.9, 1.2), [寄存器], c: luma(100)); sm((15.4, 1.2), [现在的映射], c: luma(100)); sm((18.6, 1.2), [被覆盖的原映射], c: luma(100))
  rect((12.0, Y(5) - 0.5), (20.8, 0.5), stroke: 1.4pt + accent, fill: white, radius: 0.1)
  rect((12.0, Y(1) - 0.5), (20.8, Y(1) + 0.5), stroke: none, fill: accent.lighten(85%))
  for (i, (r, n, o)) in rat.enumerate() {
    if i > 0 { line((12.0, Y(i) + 0.5), (20.8, Y(i) + 0.5), stroke: 0.4pt + accent.lighten(40%)) }
    content((12.9, Y(i)), raw(r))
    content((15.4, Y(i)), text(fill: accent, weight: "bold", raw(n)))
    content((18.6, Y(i)), if o == none { text(size: 6.5pt, fill: luma(100))[不变] } else { text(size: 6.5pt, fill: luma(100), strike(raw(o))) })
  }
  // 指令到 RAT：查源操作数
  arr((8.8, Y(2.5)), (12.0, Y(2.5)))
  sm((10.4, Y(2.5) + 0.5), [查出源操作数], c: accent)

  // 空闲表（先进先出）
  let fy = -8.3
  for (k, t) in ([p38], [p39], [p40], [...]).enumerate() {
    rect((12.0 + k * 2.1, fy - 0.55), (14.1 + k * 2.1, fy + 0.55), stroke: 1.2pt + accent, fill: if k == 0 { accent.lighten(80%) } else { white })
    content((13.05 + k * 2.1, fy), raw(t.text))
  }
  sm((12.0, fy - 1.15), [空闲表（先进先出，左端是队头）], c: accent, anchor: "west")
  arr((13.05, fy + 0.55), (13.05, Y(5) - 0.5))
  sm((13.4, (fy + Y(5)) / 2 + 0.25), [取队头作新的目的寄存器，并更新 RAT], c: accent, anchor: "west")
  arr((12.0, fy), (6.9, fy), (6.9, Y(5) - 0.55))
  sm((9.4, fy + 0.4), [取队头作目的], c: accent)

  // 物理寄存器堆
  let gy = -12.8
  let w = 2.1
  let x0 = 3.8
  content((0, gy), anchor: "west", text(weight: "bold", fill: accent)[物理寄存器堆])
  let cells = ("p0", "p1", "…", "p31", "p32", "p33", "p34", "p35", "p36", "p37")
  for (k, t) in cells.enumerate() {
    let alloc = k >= 4
    rect((x0 + k * w, gy - 0.55), (x0 + (k + 1) * w, gy + 0.55), stroke: (if alloc { 1.2pt + accent } else { 0.7pt + ink }),
      fill: if alloc { accent.lighten(80%) } else { luma(238) })
    content((x0 + (k + 0.5) * w, gy), raw(t))
  }
  sm((x0 + 0.5 * w, gy - 1.1), [p0 恒为 0], c: luma(100))
  line((x0 + 4 * w, gy - 0.9), (x0 + 10 * w, gy - 0.9), stroke: 0.8pt + accent)
  sm((x0 + 7 * w, gy - 1.35), [刚分配的 p32 到 p37], c: accent)
  // p36 取代 p33
  let c33 = x0 + 5.5 * w
  let c36 = x0 + 8.5 * w
  arr((c33, gy + 0.55), (c33, gy + 1.2), (c36, gy + 1.2), (c36, gy + 0.6))
  sm(((c33 + c36) / 2, gy + 1.7), [x1 的映射从 p33 换成 p36，p33 里的值没有被改写], c: accent)
})
