// 多周期处理器的微程序控制器：控制存储器 + 微程序计数器 + 分派表。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.6)
  let w(..pts) = line(..pts, stroke: 0.9pt + ink, mark: m)
  let box(a, b, body, fill: white, s: 0.9pt + ink) = {
    rect(a, b, radius: 0.12, stroke: s, fill: fill)
    content((a, 50%, b), align(center, body))
  }
  let small(b) = text(size: 6.5pt, b)
  // 微程序计数器
  box((0, 2.0), (1.6, 3.0), [μPC], fill: luma(235))
  w((1.6, 2.5), (3.0, 2.5))
  // 控制存储器
  rect((3.0, 1.0), (8.0, 4.0), radius: 0.12, stroke: 1.4pt + accent, fill: accent.lighten(92%))
  line((6.6, 1.0), (6.6, 4.0), stroke: 0.6pt + accent)
  content((4.8, 2.8), align(center)[*控制存储器*\ #small[每个字是一条微指令]])
  content((4.8, 1.6), small[控制位])
  content((7.3, 2.5), align(center, small[下一\ 地址]))
  content((2.3, 2.5), anchor: "south", text(size: 6pt)[地址])
  // 控制位送数据通路
  w((4.8, 4.0), (4.8, 5.0))
  content((4.8, 5.05), anchor: "south", small[控制信号 → 多周期数据通路（这一拍做什么）])
  // 下一地址
  w((8.0, 2.8), (9.0, 2.8))
  rect((9.0, 1.4), (9.5, 3.2), radius: 0.25, stroke: 0.9pt + ink)
  content((9.25, 3.5), small[选择])
  content((10.2, 3.6), anchor: "west", text(size: 6pt)[下一地址字段是 DISPATCH 时\ 选分派表的输出])
  w((9.5, 2.3), (10.2, 2.3), (10.2, 0.2), (-0.6, 0.2), (-0.6, 2.5), (0, 2.5))
  // 分派表
  box((0.4, -1.9), (2.8, -0.5), [IR\ #small[指令寄存器]], fill: luma(235))
  w((2.8, -1.2), (4.6, -1.2))
  content((3.7, -1.15), anchor: "south", text(size: 6pt)[opcode])
  box((4.6, -1.9), (7.8, -0.5), [分派表\ #small[opcode → 首条微指令]])
  w((7.8, -1.2), (8.6, -1.2), (8.6, 1.8), (9.0, 1.8))
  content((5.0, 0.2), anchor: "south", text(size: 6pt)[μPC ← 下一条微指令的地址（每个时钟沿）])
})
