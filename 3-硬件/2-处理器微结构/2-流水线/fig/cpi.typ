// 同一个求和任务（累加 10 到 1）在各个版本上的完成时间。周期数来自 code/test.py 的输出。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
// （名称，周期数，指令条数，周期长度 ps）
#let rows = (
  ([单周期处理器], 43, 43, 800),
  ([理想流水线（手工插入 nop）], 107, 103, 200),
  ([硬件停顿], 107, 81, 200),
  ([加入前递], 85, 81, 200),
  ([预测不跳转并冲刷], 67, 43, 200),
)
#canvas(length: 0.6cm, {
  import draw: *
  let u = 0.0005
  content((0, 1.0), anchor: "west", text(weight: "bold")[完成同一个求和任务所需的时间（ns），周期长度取 800 ps 和 200 ps])
  for (i, (name, c, n, t)) in rows.enumerate() {
    let y = -i * 1.3
    let ns = c * t / 1000
    content((-0.3, y), anchor: "east", name)
    let w = c * t * u
    rect((0, y - 0.4), (w, y + 0.4), fill: if i == 0 { luma(200) } else { accent.lighten(35%) }, stroke: none)
    content((w + 0.2, y), anchor: "west",
      [#int(ns).#calc.rem(int(ns * 10), 10) ns（#c 个周期，#n 条指令，CPI = #calc.round(c / n, digits: 2)）])
  }
})
