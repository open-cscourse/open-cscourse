// 处理器与加速器的三种连接方式。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let box(x, y, w, h, body, hl: false) = {
    rect((x, y), (x + w, y + h), radius: 0.12, stroke: 1pt + (if hl { accent } else { ink }), fill: if hl { accent.lighten(85%) } else { luma(240) })
    content((x + w / 2, y + h / 2), align(center, text(size: 7pt, body)))
  }
  // 三列，每列一种耦合方式
  let cols = (0, 6.5, 13.0)
  let titles = ([紧耦合：扩展指令], [核内的矩阵单元], [松耦合：总线与 DMA])
  for (c, x) in cols.enumerate() {
    content((x + 2.4, 7.6), text(weight: "bold")[#titles.at(c)])
  }
  // 紧耦合：核的流水线旁挂一个协处理器，共用寄存器
  box(0, 3.4, 4.8, 3.2, [处理器核\ 取指、译码、寄存器堆])
  box(0, 0.4, 4.8, 1.8, [协处理器], hl: true)
  line((2.4, 3.4), (2.4, 2.2), stroke: 0.9pt + accent, mark: m(accent))
  line((2.7, 2.2), (2.7, 3.4), stroke: 0.9pt + accent, mark: m(accent))
  content((2.9, 2.8), anchor: "west", text(size: 6pt, fill: accent)[指令与操作数])
  // 核内矩阵单元：GPU 的张量核
  box(6.5, 3.4, 4.8, 3.2, [多个线程束\ 共用一个调度器])
  box(6.5, 0.4, 2.2, 1.8, [标量与向量\ 执行单元])
  box(9.1, 0.4, 2.2, 1.8, [张量核], hl: true)
  line((7.6, 3.4), (7.6, 2.2), stroke: 0.9pt + ink, mark: m(ink))
  line((10.2, 3.4), (10.2, 2.2), stroke: 0.9pt + accent, mark: m(accent))
  // 松耦合
  box(13, 4.2, 4.8, 2.4, [处理器核])
  box(13, 0.4, 4.8, 1.8, [加速器], hl: true)
  rect((13, 2.6), (17.8, 3.4), radius: 0.1, stroke: 0.8pt + ink, fill: luma(225))
  content((15.4, 3.0), text(size: 7pt)[共享内存与总线])
  line((15.4, 4.2), (15.4, 3.4), stroke: 0.8pt + ink, mark: m(ink))
  line((15.4, 2.2), (15.4, 2.6), stroke: 0.9pt + accent, mark: m(accent))
})
