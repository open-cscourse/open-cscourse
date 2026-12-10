// 处理器 = 指令集状态机：状态元件在时钟沿更新，组合逻辑算出下一状态。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let box(a, b, body, f: white) = {
    rect(a, b, radius: 0.12, stroke: 1pt + ink, fill: f)
    content((a, 50%, b), align(center, body))
  }
  content((-0.3, 3.5), anchor: "east", align(right, text(weight: "bold", fill: accent)[状态\ #text(size: 6.5pt, weight: "regular")[时钟沿更新]]))
  box((0, 3), (2.6, 4), [PC], f: accent.lighten(85%))
  box((3, 3), (7.4, 4), [寄存器 x0–x31], f: accent.lighten(85%))
  box((7.8, 3), (11, 4), [内存 M], f: accent.lighten(85%))
  box((1.5, 0), (9.5, 1.6), [*组合逻辑*：取 M\[PC\] 处的指令，\ 按指令集手册算出新的 PC、寄存器和内存])
  let m = (end: ">", fill: ink, scale: 0.6)
  line((5.5, 3), (5.5, 1.6), mark: m, stroke: 0.9pt + ink)
  content((5.6, 2.3), anchor: "west", text(size: 7pt)[当前状态 S])
  let a = (end: ">", fill: accent, scale: 0.6)
  line((9.5, 0.8), (11.8, 0.8), (11.8, 4.6), (1.3, 4.6), stroke: 0.9pt + accent)
  for x in (1.3, 5.2, 9.4) { line((x, 4.6), (x, 4.0), mark: a, stroke: 0.9pt + accent) }
  content((11.9, 2.3), anchor: "west", text(size: 7pt, fill: accent)[下一状态 S′])
})
