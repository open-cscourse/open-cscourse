#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FCEAEA")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Top half: Traditional separate compilation
  rect((0, 3.5), (16.0, 6.8), radius: 4pt, stroke: 0.8pt + bad, fill: rgb("#FFFDFD"))
  content((8.0, 6.35), text(weight: "bold", fill: bad)[传统分离编译（-O2）：目标文件边界阻断跨文件分析])

  rect((0.4, 4.0), (4.5, 5.6), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((2.45, 5.12), text(weight: "bold")[`lto_caller.o`（机器码）])
  content((2.45, 4.42), text(size: 7.8pt, fill: bad)[循环内保留 `call` 指令])

  line((4.95, 3.95), (4.95, 5.65), stroke: (paint: bad, thickness: 1.3pt, dash: "dashed"))
  content((4.95, 3.72), text(size: 7.2pt, fill: bad)[单元隔墙])

  rect((5.4, 4.0), (9.6, 5.6), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((7.5, 5.12), text(weight: "bold")[`lto_callee.o`（机器码）])
  content((7.5, 4.42), text(size: 7.8pt, fill: bad)[未知实参，保留通用 `imul`])

  rect((10.6, 4.0), (15.6, 5.6), radius: 3pt, stroke: 0.8pt + bad, fill: softbad)
  content((13.1, 5.12), text(weight: "bold")[链接器只做符号重定位])
  content((13.1, 4.42), text(size: 7.8pt)[每次迭代承担调用与乘法])

  line((9.6, 4.8), (10.6, 4.8), stroke: 0.9pt + bad, mark: (end: ">"))

  // Bottom half: LTO
  rect((0, 0), (16.0, 3.1), radius: 4pt, stroke: 0.9pt + accent, fill: rgb("#FCFFFF"))
  content((8.0, 2.65), text(weight: "bold", fill: accent)[链接时优化（-O2 -flto）：推迟至链接期合并中间表示])

  rect((0.4, 0.4), (4.5, 2.0), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((2.45, 1.52), text(weight: "bold")[`lto_caller.o`（内嵌 IR）])
  content((2.45, 0.82), text(size: 7.8pt)[携带实参常量 `factor = 8`])

  rect((5.0, 0.4), (9.2, 2.0), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((7.1, 1.52), text(weight: "bold")[`lto_callee.o`（内嵌 IR）])
  content((7.1, 0.82), text(size: 7.8pt)[携带限幅与乘法函数体])

  rect((10.2, 0.4), (15.6, 2.0), radius: 3pt, stroke: 1.0pt + accent, fill: white)
  content((12.9, 1.52), text(weight: "bold", fill: accent)[全模块合并优化与代码生成])
  content((12.9, 0.82), text(size: 7.8pt)[跨文件内联，`* 8` 化为 SIMD `<< 3`])

  line((9.2, 1.2), (10.2, 1.2), stroke: 1.0pt + accent, mark: (end: ">"))
})
