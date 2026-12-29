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

  content((1.35, 3.52), anchor: "east", text(size: 7.6pt, fill: accent)[通信流])
  content((1.35, 1.98), anchor: "east", text(size: 7.6pt)[计算流])

  line((7.8, 1.18), (7.8, 4.50), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))
  content((4.65, 4.42), text(size: 7.4pt)[前向传播（按层预取参数，用完即弃）])
  content((11.65, 4.42), text(size: 7.4pt)[反向传播（预取上层参数 + 异步散播梯度）])

  let comm_fwd = (
    (1.50, 2.85, soft-accent, accent, [AG\ 层 1]),
    (3.00, 4.50, soft-accent, accent, [预取\ AG 层 2]),
    (4.70, 6.20, soft-accent, accent, [预取\ AG 层 3]),
  )
  for (x1, x2, bg, st, lbl) in comm_fwd {
    rect((x1, 3.05), (x2, 3.98), radius: 2.5pt, fill: bg, stroke: 0.7pt + st)
    content(((x1 + x2) / 2, 3.52), align(center, text(size: 6.7pt)[#lbl]))
  }

  let comp_fwd = (
    (2.95, 4.60, soft-ink, ink, [前向层 1]),
    (4.70, 6.30, soft-ink, ink, [前向层 2]),
    (6.40, 7.65, soft-ink, ink, [前向\ 层 3]),
  )
  for (x1, x2, bg, st, lbl) in comp_fwd {
    rect((x1, 1.55), (x2, 2.40), radius: 2.5pt, fill: bg, stroke: 0.7pt + st)
    content(((x1 + x2) / 2, 1.98), align(center, text(size: 6.8pt)[#lbl]))
  }

  let comm_bwd = (
    (8.00, 9.50, soft-accent, accent, [预取\ AG 层 2]),
    (9.70, 11.05, soft-bad, bad, [散播\ RS 层 3]),
    (11.15, 12.50, soft-accent, accent, [预取\ AG 层 1]),
    (12.60, 13.95, soft-bad, bad, [散播\ RS 层 2]),
    (14.15, 15.45, soft-bad, bad, [散播\ RS 层 1]),
  )
  for (x1, x2, bg, st, lbl) in comm_bwd {
    rect((x1, 3.05), (x2, 3.98), radius: 2.5pt, fill: bg, stroke: 0.7pt + st)
    content(((x1 + x2) / 2, 3.52), align(center, text(size: 6.7pt)[#lbl]))
  }

  let comp_bwd = (
    (8.00, 9.65, soft-ink, ink, [反向层 3]),
    (9.75, 12.40, soft-ink, ink, [反向层 2]),
    (12.55, 14.10, soft-ink, ink, [反向层 1]),
  )
  for (x1, x2, bg, st, lbl) in comp_bwd {
    rect((x1, 1.55), (x2, 2.40), radius: 2.5pt, fill: bg, stroke: 0.7pt + st)
    content(((x1 + x2) / 2, 1.98), align(center, text(size: 6.8pt)[#lbl]))
  }

  line((2.80, 3.05), (3.05, 2.40), mark: (end: ">", size: 0.11), stroke: 0.6pt + accent)
  line((4.40, 3.05), (4.80, 2.40), mark: (end: ">", size: 0.11), stroke: 0.6pt + accent)
  line((6.10, 3.05), (6.50, 2.40), mark: (end: ">", size: 0.11), stroke: 0.6pt + accent)
  line((9.40, 3.05), (9.85, 2.40), mark: (end: ">", size: 0.11), stroke: 0.6pt + accent)
  line((9.60, 2.40), (9.85, 3.05), mark: (end: ">", size: 0.11), stroke: 0.6pt + bad)

  line((1.45, 1.12), (15.6, 1.12), mark: (end: ">", size: 0.14), stroke: 0.8pt + ink)
  content((8.5, 0.68), text(size: 6.9pt, fill: muted)[AG 为参数全收集，RS 为梯度归约散播，显存峰值仅需同时暂存当前层与下一预取层完整权重])
})
