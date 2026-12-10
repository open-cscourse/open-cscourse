// 两种时空图：纵向是指令，横向是时钟周期，格子里是该指令此刻所处的阶段。
// idle：一次访存缺失让流水线空转；fine：细粒度多线程里同一个线程的相邻两条指令相隔两个周期。
// 用法：typst compile --root <仓库根> --input fig=idle timeline.typ timeline-idle.svg
// 蓝色表示这一步新加的内容，红色表示被作废的指令，灰色是普通的阶段格子。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#let which = sys.inputs.at("fig", default: "idle")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let S = ("IF", "ID", "EX", "MEM", "WB")
#let go(c) = S.enumerate().map(((i, s)) => (c + i, s))
// 格子的样式：n 普通，a 新增（蓝），k 被作废（红）
#let figs = (
  idle: (
    rows: (
      ("lw x5, 0(x1)", go(1)),
      ("addi x5, x5, 3　先取进来", ((2, "IF"), (3, "ID"), (4, "ID", "k"))),
      ("addi x5, x5, 3　重新取指", go(8)),
      ("sw x5, 0(x1)", go(9)),
    ),
    bar: (4, 7, "取回数据需要 4 个周期"),
    arrows: ((4, 7, "n", 2, 8, "s", "a"),),
    note: "lw 在访存级发现数据不在近处，它后面已经取进来的指令作废，线程停止取指。数据在第 8 个周期回来之前，第 5 到第 7 个周期的取指级、译码级、执行级都是空的。",
    n: 13),
  fine: (
    rows: (
      ("A：addi x1, x0, 5", go(1)),
      ("A：add x3, x1, x1", go(3)),
      ("B：lw x6, 0(x2)", go(2), "a"),
      ("B：addi x7, x6, 1", go(4), "a"),
    ),
    arrows: ((0, 5, "s", 1, 5, "n", "a"),),
    note: "A 的两条相邻指令之间隔着 B 的一条，所以 add 到达执行级时，addi 正在写回级：结果只需要从 MEM/WB 寄存器前递。",
    n: 8),
)

#let cw = 1.35
#let gap = 0.3
#let ch = 0.6
#let pitch = 0.85
#let lw = 5.8

#canvas(length: 0.75cm, {
  import draw: *
  let f = figs.at(which)
  let pos(r, c, a) = {
    let x0 = lw + (c - 1) * cw
    let y1 = -r * pitch
    let y0 = y1 - ch
    let x1 = x0 + cw - gap
    if a == "n" { ((x0 + x1) / 2, y1) }
    else if a == "s" { ((x0 + x1) / 2, y0) }
    else if a == "e" { (x1, (y0 + y1) / 2) }
    else if a == "w" { (x0, (y0 + y1) / 2) }
    else { ((x0 + x1) / 2, (y0 + y1) / 2) }
  }
  for c in range(1, f.n + 1) {
    content(pos(-1, c, "c"), text(size: 6.5pt, fill: luma(100))[#c])
  }
  content((lw - 0.3, pos(-1, 1, "c").at(1)), anchor: "east", text(size: 6.5pt, fill: luma(100))[时钟周期])
  for (r, row) in f.rows.enumerate() {
    let (label, cells) = (row.at(0), row.at(1))
    let mark = row.len() > 2
    content((lw - 0.3, pos(r, 1, "c").at(1)), anchor: "east",
      text(fill: if mark { accent } else { ink }, raw(label)))
    for t in cells {
      let (c, name) = (t.at(0), t.at(1))
      let k = if t.len() > 2 { t.at(2) } else if mark { "a" } else { "n" }
      let col = if k == "a" { accent } else if k == "k" { bad } else { ink }
      let fill = if k == "a" { accent.lighten(85%) } else if k == "k" { bad.lighten(88%) } else { luma(238) }
      let (x, y) = pos(r, c, "w")
      rect((x, y - ch / 2), (x + cw - gap, y + ch / 2), fill: fill, stroke: 0.8pt + col, radius: 0.08)
      content(pos(r, c, "c"), text(size: 6.5pt, fill: col, if k == "k" { name + " ×" } else { name }))
    }
  }
  let nr = f.rows.len()
  if "bar" in f {
    let (c0, c1, txt) = f.bar
    let (x, y) = pos(nr, c0, "w")
    rect((x, y - ch / 2), (x + (c1 - c0 + 1) * cw - gap, y + ch / 2), fill: accent.lighten(85%), stroke: 0.8pt + accent, radius: 0.08)
    content((x + ((c1 - c0 + 1) * cw - gap) / 2, y), text(size: 6.5pt, fill: accent, txt))
    content((lw - 0.3, y), anchor: "east", text(fill: accent)[数据存储器])
  }
  for a in f.arrows {
    let col = accent
    let p0 = pos(a.at(0), a.at(1), a.at(2))
    let p1 = pos(a.at(3), a.at(4), a.at(5))
    line(p0, p1, stroke: 1.2pt + col, mark: (end: ">", fill: col, scale: 0.6))
  }
  let ny = -(nr + (if "bar" in f { 1 } else { 0 })) * pitch + 0.05
  content((0, ny), anchor: "north-west",
    box(width: (lw + f.n * cw - gap) * 0.75cm, text(size: 6.5pt, fill: accent, f.note)))
})
