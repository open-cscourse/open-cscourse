#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let bad_bg = rgb("#FFF0F0")
#let muted = rgb("#60707E")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 左框：M x N 直译耦合
  rect((0, 0), (7.1, 6.2), radius: 4pt, stroke: 0.7pt + rgb("#E3B5B5"), fill: rgb("#FFFDFD"))
  content((3.55, 5.75), text(weight: "bold", fill: bad)[直译架构：4 × 4 = 16 套翻译器])

  let langs = ("C", "Rust", "Swift", "Julia")
  let isas = ("x86-64", "Arm64", "RISC-V", "GPU")

  for (idx, l) in langs.enumerate() {
    let y = 4.65 - idx * 1.15
    rect((0.45, y - 0.32), (2.15, y + 0.32), radius: 3pt, stroke: 0.7pt + bad, fill: bad_bg)
    content((1.3, y), l)
  }
  for (idx, a) in isas.enumerate() {
    let y = 4.65 - idx * 1.15
    rect((4.95, y - 0.32), (6.65, y + 0.32), radius: 3pt, stroke: 0.7pt + ink, fill: rgb("#F3F5F7"))
    content((5.8, y), a)
  }
  for i in range(4) {
    for j in range(4) {
      let y1 = 4.65 - i * 1.15
      let y2 = 4.65 - j * 1.15
      line((2.15, y1), (4.95, y2), stroke: 0.5pt + rgb("#DF8A8A"))
    }
  }
  content((3.55, 0.42), text(size: 7.8pt, fill: muted)[每增一门语言需重写全部后端])

  // 右框：M + N 三段漏斗与多层 IR
  rect((7.7, 0), (17.5, 6.2), radius: 4pt, stroke: 0.7pt + rgb("#A5D2DA"), fill: rgb("#FAFEFF"))
  content((12.6, 5.75), text(weight: "bold", fill: accent)[多层 IR 解耦：4 前端 + 4 后端 = 8 个模块])

  for (idx, l) in langs.enumerate() {
    let y = 4.65 - idx * 1.15
    rect((8.0, y - 0.32), (9.45, y + 0.32), radius: 3pt, stroke: 0.7pt + accent, fill: soft)
    content((8.725, y), l)
    line((9.45, y), (10.35, 3.7), stroke: 0.65pt + accent, mark: (end: ">", size: 0.14))
  }

  // 中间三层 IR 下降阶梯
  rect((10.35, 1.0), (14.65, 5.05), radius: 4pt, stroke: 0.9pt + accent, fill: white)
  rect((10.55, 4.05), (14.45, 4.78), radius: 3pt, stroke: 0.65pt + accent, fill: soft)
  content((12.50, 4.41), [高层 HIR (语法树)])
  line((12.50, 4.05), (12.50, 3.55), stroke: 0.7pt + accent, mark: (end: ">", size: 0.14))

  rect((10.55, 2.65), (14.45, 3.55), radius: 3pt, stroke: 0.8pt + accent, fill: rgb("#D0EEF3"))
  content((12.50, 3.10), text(weight: "bold", fill: accent)[中层 MIR (SSA 优化)])
  line((12.50, 2.65), (12.50, 2.15), stroke: 0.7pt + accent, mark: (end: ">", size: 0.14))

  rect((10.55, 1.28), (14.45, 2.15), radius: 3pt, stroke: 0.65pt + accent, fill: soft)
  content((12.50, 1.71), [低层 LIR (指令选择)])

  for (idx, a) in isas.enumerate() {
    let y = 4.65 - idx * 1.15
    rect((15.65, y - 0.32), (17.20, y + 0.32), radius: 3pt, stroke: 0.7pt + ink, fill: rgb("#F3F5F7"))
    content((16.425, y), a)
    line((14.65, 2.2), (15.65, y), stroke: 0.65pt + accent, mark: (end: ">", size: 0.14))
  }
  content((12.6, 0.42), text(size: 7.8pt, fill: muted)[通用优化在中层只实现一次，逐级下降至目标硬件])
})
