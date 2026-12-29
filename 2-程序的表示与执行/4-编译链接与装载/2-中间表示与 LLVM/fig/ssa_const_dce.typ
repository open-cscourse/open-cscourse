#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let muted = rgb("#60707E")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：第 1 遍 常量沿 def-use 链折叠传播
  rect((0, 0), (8.1, 6.6), radius: 4pt, stroke: 0.75pt + accent, fill: rgb("#FAFEFF"))
  content((4.05, 6.18), text(weight: "bold", fill: accent)[第 1 遍：沿 def-use 链常量折叠与传播])

  let cbox(y, code, tag, hi: false) = {
    let sc = if hi { accent } else { ink }
    let fc = if hi { soft } else { white }
    rect((0.45, y - 0.36), (5.55, y + 0.36), radius: 3pt, stroke: 0.7pt + sc, fill: fc)
    content((0.65, y), anchor: "west", text(size: 7.5pt, raw(code)))
    rect((5.85, y - 0.30), (7.75, y + 0.30), radius: 3pt, stroke: 0.65pt + accent, fill: soft)
    content((6.80, y), text(size: 7.4pt, weight: "bold", fill: accent, tag))
  }

  cbox(5.25, "%scale.0 = mul 2, 3", "折叠 = 6")
  cbox(4.15, "%step.0  = add %scale.0, 4", "传播 = 10")
  cbox(3.05, "%dead.0  = mul %step.0, 5", "传播 = 50")
  cbox(1.95, "%dead2.0 = add %dead.0, 1", "传播 = 51")
  cbox(0.85, "%acc.2   = add %acc.1, 10", "立即数替换", hi: true)

  line((3.0, 4.89), (3.0, 4.51), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  line((3.0, 3.79), (3.0, 3.41), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  line((3.0, 2.69), (3.0, 2.31), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  line((5.55, 4.00), (5.72, 4.00), (5.72, 1.05), (5.55, 1.05), stroke: 0.8pt + accent, mark: (end: ">", size: 0.14))

  // 右面板：第 2 遍 零使用计数连锁死代码消除
  rect((8.7, 0), (16.8, 6.6), radius: 4pt, stroke: 0.75pt + bad, fill: rgb("#FFFDFD"))
  content((12.75, 6.18), text(weight: "bold", fill: bad)[第 2 遍：按使用计数为 0 反向连锁消除])

  let dbox(y, code, status) = {
    rect((9.15, y - 0.36), (14.15, y + 0.36), radius: 3pt, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"), fill: rgb("#FFF2F2"))
    content((9.35, y), anchor: "west", text(size: 7.5pt, fill: muted, raw(code)))
    line((9.30, y), (13.95, y), stroke: 0.8pt + bad)
    content((15.40, y), text(size: 7.4pt, weight: "bold", fill: bad, status))
  }

  dbox(5.25, "%dead2.0 = add 50, 1", "uses=0 删")
  dbox(4.15, "%dead.0  = mul 10, 5", "计数→0 删")
  dbox(3.05, "%step.0  = add 6, 4", "计数→0 删")
  dbox(1.95, "%scale.0 = mul 2, 3", "计数→0 删")

  line((11.65, 4.89), (11.65, 4.51), stroke: 0.75pt + bad, mark: (end: ">", size: 0.14))
  line((11.65, 3.79), (11.65, 3.41), stroke: 0.75pt + bad, mark: (end: ">", size: 0.14))
  line((11.65, 2.69), (11.65, 2.31), stroke: 0.75pt + bad, mark: (end: ">", size: 0.14))

  rect((9.15, 0.48), (16.35, 1.25), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((12.75, 0.86), text(size: 7.8pt, weight: "bold", fill: accent)[entry 块仅剩 1 条跳转，静态指令 21 → 15 条])
})
