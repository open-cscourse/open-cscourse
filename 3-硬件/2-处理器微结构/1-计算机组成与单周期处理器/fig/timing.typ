// 单周期处理器的时钟周期由最慢的指令（lw）决定。延迟取教学用的典型值。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let u = 0.018  // 每皮秒的长度
  let steps = (("取指", 200), ("读寄存器", 100), ("ALU", 200), ("访存", 200), ("写回", 100))
  let cols = (accent.lighten(30%), accent.lighten(50%), accent.lighten(30%), accent.lighten(50%), accent.lighten(30%))
  let rows = (("lw", (0, 1, 2, 3, 4)), ("sw", (0, 1, 2, 3)), ("add", (0, 1, 2, 4)), ("beq", (0, 1, 2)))
  for (r, (name, used)) in rows.enumerate() {
    let y = -r * 0.9
    content((-0.3, y + 0.3), anchor: "east", raw(name))
    let x = 0
    for i in used {
      let (s, d) = steps.at(i)
      rect((x, y), (x + d * u, y + 0.6), fill: cols.at(i), stroke: 0.6pt + white)
      content((x + d * u / 2, y + 0.3), text(size: 6.5pt, fill: white, weight: "bold", s))
      x += d * u
    }
    content((x + 0.15, y + 0.3), anchor: "west", text(size: 7pt)[#(used.map(i => steps.at(i).at(1)).sum()) ps])
  }
  let T = 800 * u
  line((T, 0.9), (T, -3.0), stroke: (paint: rgb("#C92A2A"), thickness: 1pt, dash: "dashed"))
  content((T, 1.1), anchor: "south", text(size: 7pt, fill: rgb("#C92A2A"))[时钟周期 = 800 ps（由 lw 决定）])
  line((0, 0.9), (0, -3.0), stroke: 0.6pt + gray)
})
