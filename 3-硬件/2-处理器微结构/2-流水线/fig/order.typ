// 一个周期里模拟器各级的求值顺序：先复制出本周期开始时的流水线寄存器，各级只读副本，再把新值写回。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.6cm, {
  import draw: *
  let names = ("WB", "MEM", "EX", "ID", "IF")
  let reads = ("m", "e", "d", "f", "pc")
  let writes = ([x\[rd\]], [memwb\ DMEM], [exmem], [idex], [ifid\ pc])
  let w = 3.2
  // 上排：本周期开始时的值
  content((-0.4, 4.2), anchor: "east", text(weight: "bold")[本周期开始时的值（只读副本）])
  content((-0.4, 2.0), anchor: "east", text(weight: "bold")[各级按从后往前的顺序求值])
  content((-0.4, -0.2), anchor: "east", text(weight: "bold")[写入真正的状态元件])
  for (i, n) in names.enumerate() {
    let x = i * w
    rect((x, 3.8), (x + w - 0.5, 4.6), radius: 0.1, fill: luma(238), stroke: 0.8pt + ink)
    content((x + (w - 0.5) / 2, 4.2), raw(reads.at(i)))
    line((x + (w - 0.5) / 2, 3.8), (x + (w - 0.5) / 2, 2.8), stroke: 0.8pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    rect((x, 1.6), (x + w - 0.5, 2.8), radius: 0.1, fill: accent.lighten(85%), stroke: 1.2pt + accent)
    content((x + (w - 0.5) / 2, 2.2), text(weight: "bold", fill: accent)[#(i + 1)　#n])
    line((x + (w - 0.5) / 2, 1.6), (x + (w - 0.5) / 2, 0.6), stroke: 0.8pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    rect((x, -0.6), (x + w - 0.5, 0.6), radius: 0.1, fill: luma(238), stroke: 0.8pt + ink)
    content((x + (w - 0.5) / 2, 0), text(size: 7pt, writes.at(i)))
  }
})
