// 记分板：KERNEL 在第 8 个周期开始发射之前的快照。蓝色是记分板新加的结构（可用周期表与三种检查）。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

// 把指令里的 x1 标成红色，其余照常
#let ins(op, a, b, c) = {
  let f(r) = if r == "x1" { text(fill: bad, weight: "bold", raw(r)) } else { raw(r) }
  raw(op + " ") + f(a) + raw(",") + f(b) + if c != none { raw("," + c) }
}
#let rows = (
  (ins("addi", "x2", "x1", "1"), [不能发射，x1 要到第 10 个周期才可用（RAW）]),
  (ins("mul", "x1", "x11", "x11"), [不能发射，x1 还有未完成的写（WAW），更老的 addi 还没有读走 x1（WAR）]),
  (ins("addi", "x3", "x1", "2"), [不能发射，同样被 x1 的相关挡住]),
  (ins("mul", "x1", "x12", "x12"), [不能发射，同样被 x1 的相关挡住]),
  (ins("addi", "x4", "x1", "3"), [不能发射，同样被 x1 的相关挡住]),
  (ins("mul", "x1", "x13", "x13"), [不能发射，同样被 x1 的相关挡住]),
  (ins("addi", "x5", "x1", "4"), [不能发射，同样被 x1 的相关挡住]),
)
#let hd(body) = text(weight: "bold", body)

#stack(dir: ttb, spacing: 12pt,
  [
    #text(weight: "bold")[指令窗口] #text(size: 6.5pt, fill: luma(100))[（只列出尚未发射的指令，最老的在上）]
    #v(2pt)
    #table(columns: (auto, auto), inset: (x: 6pt, y: 4pt), align: left + horizon,
      stroke: (x, y) => (bottom: if y == 0 { 0.8pt + ink } else { 0.4pt + luma(200) }),
      fill: (x, y) => if y > 0 and x == 1 { accent.lighten(92%) },
      hd[指令], text(fill: accent, weight: "bold")[第 8 个周期能否发射],
      ..rows.map(r => (r.at(0), text(fill: accent, r.at(1)))).flatten())
  ],
  [
    #text(weight: "bold", fill: accent)[寄存器的可用周期] #text(size: 6.5pt, fill: luma(100))[（未列出的寄存器早已可用）]
    #v(2pt)
    #table(columns: 6, inset: (x: 8pt, y: 4pt), align: center + horizon,
      stroke: (x, y) => (bottom: if y == 0 { 1.2pt + accent } else { 0.4pt + accent }, top: if y == 0 { 1.2pt + accent }),
      fill: (x, y) => if x == 1 { bad.lighten(88%) } else if y == 0 { accent.lighten(88%) },
      hd[寄存器], text(fill: bad, weight: "bold", raw("x1")), raw("x10"), raw("x11"), raw("x12"), raw("x13"),
      hd[可用周期], text(fill: bad, weight: "bold")[10], [6], [7], [9], [10])
    #v(2pt)
    #text(size: 6.5pt, fill: luma(100))[x1 的值要等第 6 个周期发射的 mul 算完，到第 10 个周期才可用。]
  ],
)
