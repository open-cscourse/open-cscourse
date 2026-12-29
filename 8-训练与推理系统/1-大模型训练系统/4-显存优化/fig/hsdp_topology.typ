#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FCEAEA")
#let soft-ink = rgb("#EEF2F5")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.3, 2.85), (15.9, 4.58), radius: 4pt, fill: soft-ink, stroke: 0.8pt + ink)
  rect((0.3, 0.22), (15.9, 1.95), radius: 4pt, fill: soft-ink, stroke: 0.8pt + ink)

  content((0.6, 4.30), anchor: "west", text(size: 7.4pt)[节点 0（内层 FSDP 组）])
  content((15.6, 4.30), anchor: "east", text(size: 7.0pt, fill: accent)[节点内 NVLink 域 (400-900 GB/s)：高频 AG / RS])
  line((1.8, 4.00), (14.4, 4.00), stroke: 1.5pt + accent)

  content((0.6, 0.50), anchor: "west", text(size: 7.4pt)[节点 1（内层 FSDP 组）])
  content((15.6, 0.50), anchor: "east", text(size: 7.0pt, fill: accent)[节点内 NVLink 域 (400-900 GB/s)：高频 AG / RS])
  line((1.8, 0.80), (14.4, 0.80), stroke: 1.5pt + accent)

  let xcoords = (2.1, 4.9, 11.3, 14.1)
  for i in range(4) {
    let xc = xcoords.at(i)
    rect((xc - 1.15, 2.98), (xc + 1.15, 3.72), radius: 2.5pt, fill: white, stroke: 0.8pt + accent)
    content((xc, 3.35), align(center, text(size: 6.9pt)[GPU #i\ 分片 #i (1/4)]))
    line((xc, 3.72), (xc, 4.00), stroke: 1.0pt + accent)

    rect((xc - 1.15, 1.08), (xc + 1.15, 1.82), radius: 2.5pt, fill: white, stroke: 0.8pt + accent)
    content((xc, 1.45), align(center, text(size: 6.9pt)[GPU #(i + 4)\ 分片 #i (1/4)]))
    line((xc, 1.08), (xc, 0.80), stroke: 1.0pt + accent)

    line(
      (xc, 2.98),
      (xc, 1.82),
      mark: (start: ">", end: ">", size: 0.11),
      stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"),
    )
  }

  rect((5.3, 2.08), (10.9, 2.72), radius: 3pt, fill: soft-bad, stroke: 0.7pt + bad)
  content((8.1, 2.40), align(center, text(size: 6.9pt, fill: bad)[跨节点网络域 (25-50 GB/s)\ 同号分片仅做低频 1/4 梯度全归约]))
})
