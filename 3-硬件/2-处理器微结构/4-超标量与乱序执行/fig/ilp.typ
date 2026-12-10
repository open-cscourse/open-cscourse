// 指令级并行：KERNEL 在无限资源下每条指令最早的开始周期，画成甘特图；蓝色是关键路径。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let code = ("lw x10,0(x0)", "mul x1,x10,x10", "addi x2,x1,1",
  "lw x11,4(x0)", "mul x1,x11,x11", "addi x3,x1,2",
  "lw x12,8(x0)", "mul x1,x12,x12", "addi x4,x1,3",
  "lw x13,12(x0)", "mul x1,x13,x13", "addi x5,x1,4",
  "add x6,x2,x3", "add x7,x4,x5", "add x8,x6,x7")
#let st = (0, 3, 7, 0, 3, 7, 0, 3, 7, 0, 3, 7, 8, 8, 9)
#let la = (3, 4, 1, 3, 4, 1, 3, 4, 1, 3, 4, 1, 1, 1, 1)
#let crit = (0, 1, 2, 12, 14)
// 真依赖：生产者、使用者、寄存器、竖线位置（周期）
#let deps = (
  (0, 1, "x10", 3.0), (1, 2, "x1", 7.0), (3, 4, "x11", 3.0), (4, 5, "x1", 7.0),
  (6, 7, "x12", 3.0), (7, 8, "x1", 7.0), (9, 10, "x13", 3.0), (10, 11, "x1", 7.0),
  (2, 12, "x2", 8.06), (5, 12, "x3", 7.97), (8, 13, "x4", 7.88), (11, 13, "x5", 7.88),
  (12, 14, "x6", 9.0), (13, 14, "x7", 9.0))
#let isc(a, b) = (a, b) in ((0, 1), (1, 2), (2, 12), (12, 14))

#canvas(length: 1cm, {
  import draw: *
  let cw = 1.3
  let ph = 0.5
  let hh = 0.17
  let sh = 0.2   // 条两端各缩进的周期数，留出箭头的通道
  let X(c) = c * cw
  let Y(i) = -i * ph
  // 网格
  for c in range(0, 11) {
    line((X(c), 0.35), (X(c), Y(14) - 0.4), stroke: 0.4pt + luma(210))
    content((X(c), Y(14) - 0.6), text(size: 6.5pt, fill: luma(90))[#c])
  }
  content((X(5), Y(14) - 1.0), text(size: 6.5pt, fill: luma(90))[时钟周期])
  // 每个周期同时执行的指令数
  for c in range(0, 10) {
    let n = range(15).filter(i => st.at(i) <= c and c < st.at(i) + la.at(i)).len()
    content((X(c + 0.5), 0.6), text(size: 6.5pt)[#n])
  }
  content((-0.1, 0.6), anchor: "east", text(size: 6.5pt, fill: luma(90))[同时执行的指令数])
  // 行标签
  for i in range(15) {
    content((-0.1, Y(i)), anchor: "east", raw(code.at(i)))
    content((-2.9, Y(i)), anchor: "east", text(size: 6pt, fill: luma(120))[#i])
  }
  // 依赖箭头：先画黑色，再画蓝色
  for pass in (false, true) {
    for (a, b, r, xv) in deps {
      if isc(a, b) == pass {
        let col = if pass { accent } else { ink }
        let p0 = (X(st.at(a) + la.at(a) - sh), Y(a))
        let p1 = (X(st.at(b) + sh), Y(b))
        line(p0, (X(xv), Y(a)), (X(xv), Y(b)), p1,
          stroke: (if pass { 1.3pt } else { 0.7pt }) + col, mark: (end: ">", fill: col, scale: 0.55))
        // 寄存器名：不在关键路径上的长箭头标在起点右侧
        if b == 12 or b == 13 or a >= 12 {
          content((X(if b == 12 or b == 13 { 8.06 } else { xv }) + 0.1, Y(a)), anchor: "west", text(size: 6pt, fill: col, raw(r)))
        } else {
          content((X(xv) - 0.08, Y(b)), anchor: "east", text(size: 6pt, fill: col, raw(r)))
        }
      }
    }
  }
  // 条
  for i in range(15) {
    let c = i in crit
    rect((X(st.at(i) + sh), Y(i) - hh), (X(st.at(i) + la.at(i) - sh), Y(i) + hh), radius: 0.05,
      stroke: (if c { 1.3pt } else { 0.7pt }) + (if c { accent } else { ink }),
      fill: if c { accent.lighten(80%) } else { luma(238) })
  }
  content((0, Y(14) - 1.5), anchor: "north-west",
    text(fill: accent)[蓝色是一条关键路径，从指令 0 到指令 14 共 10 个周期；15 条指令的理想并行度是 15÷10 = 1.5 条每周期。])
})
