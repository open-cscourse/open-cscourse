#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FDECEC")
#let slate = rgb("#E2E8F0")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((1.2, 5.75), anchor: "west", text(fill: bad, size: 8.0pt)[整段预填充：1792 词元长提示独占 48 ms，同批解码被迫停顿])

  rect((1.2, 4.65), (2.3, 5.32), fill: soft, stroke: 0.7pt + accent)
  content((1.75, 4.98), text(size: 7.2pt)[解码步])

  rect((2.35, 4.65), (3.45, 5.32), fill: soft, stroke: 0.7pt + accent)
  content((2.9, 4.98), text(size: 7.2pt)[解码步])

  rect((3.5, 4.65), (12.8, 5.32), fill: softbad, stroke: 1.0pt + bad)
  content((8.15, 4.98), text(size: 7.8pt, fill: bad)[长提示一次预填充 (1792 词元，队头阻塞解码 48 ms)])

  rect((12.85, 4.65), (13.95, 5.32), fill: soft, stroke: 0.7pt + accent)
  content((13.4, 4.98), text(size: 7.2pt)[解码步])

  rect((14.0, 4.65), (15.1, 5.32), fill: soft, stroke: 0.7pt + accent)
  content((14.55, 4.98), text(size: 7.2pt)[解码步])

  line((2.9, 4.50), (13.4, 4.50), mark: (start: ">", end: ">"), stroke: 0.8pt + bad)
  content((8.15, 4.18), text(size: 7.4pt, fill: bad)[P99 词元间延迟尖峰 (ITL 飙至 48 ms)])

  line((1.2, 3.72), (15.4, 3.72), stroke: 0.5pt + slate)

  content((1.2, 3.32), anchor: "west", text(fill: accent, size: 8.0pt)[令牌预算分块预填充（每步上限 256 词元）：解码优先，剩余预算切块交错])

  for i in range(6) {
    let x0 = 1.2 + i * 2.38
    rect((x0, 1.90), (x0 + 0.72, 2.82), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
    content((x0 + 0.36, 2.36), text(size: 6.9pt)[解码\ 16])
    rect((x0 + 0.72, 1.90), (x0 + 2.24, 2.82), fill: soft, stroke: 0.8pt + accent)
    content((x0 + 1.48, 2.36), text(size: 7.1pt, fill: accent)[预填充块\ 240])
  }

  line((1.56, 1.65), (3.94, 1.65), mark: (start: ">", end: ">"), stroke: 0.8pt + accent)
  content((8.2, 1.32), text(size: 7.5pt, fill: accent)[每步平滑输出解码词元，P99 词元间延迟稳定在约 11 ms])
})
