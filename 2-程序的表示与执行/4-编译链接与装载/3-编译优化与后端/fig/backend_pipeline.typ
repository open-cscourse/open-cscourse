#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let stage(x, y, w, h, title, sub, hl: false) = {
    let st = if hl { 1.0pt + accent } else { 0.8pt + ink }
    let fl = if hl { soft } else { white }
    rect((x, y), (x + w, y + h), radius: 3.5pt, stroke: st, fill: fl)
    content((x + w / 2, y + h * 0.66), text(weight: "bold", size: 8.1pt, fill: if hl { accent } else { ink })[#title])
    content((x + w / 2, y + h * 0.30), text(size: 7.3pt, fill: muted)[#sub])
  }

  // Top row: IR -> Middle-end -> SelectionDAG
  stage(0.0, 2.7, 4.9, 1.8, "1. SSA 中间表示", "承接 2.4.2 节控制流图")
  stage(5.7, 2.7, 4.9, 1.8, "2. 中端机器无关优化", "折叠 / CSE / LICM / 内联", hl: true)
  stage(11.4, 2.7, 4.9, 1.8, "3. 指令选择（SelectionDAG）", "树覆盖产出虚拟寄存器指令", hl: true)

  line((4.9, 3.6), (5.7, 3.6), stroke: 0.9pt + ink, mark: (end: ">"))
  line((10.6, 3.6), (11.4, 3.6), stroke: 0.9pt + accent, mark: (end: ">"))

  // Turn-around arrow to bottom row
  line((13.85, 2.7), (13.85, 2.22), (2.45, 2.22), (2.45, 1.8), stroke: 0.9pt + accent, mark: (end: ">"))

  // Bottom row: RegAlloc -> Post-RA Sched -> Assembly Emission
  stage(0.0, 0.0, 4.9, 1.8, "4. 寄存器分配与栈帧布局", "冲突图着色与栈溢出读写", hl: true)
  stage(5.7, 0.0, 4.9, 1.8, "5. 流水线指令调度", "列表调度与软流水隐藏延迟", hl: true)
  stage(11.4, 0.0, 4.9, 1.8, "6. 代码输出（.s 汇编）", "补齐栈帧移交 2.4.4 汇编链接")

  line((4.9, 0.9), (5.7, 0.9), stroke: 0.9pt + accent, mark: (end: ">"))
  line((10.6, 0.9), (11.4, 0.9), stroke: 0.9pt + ink, mark: (end: ">"))
})
