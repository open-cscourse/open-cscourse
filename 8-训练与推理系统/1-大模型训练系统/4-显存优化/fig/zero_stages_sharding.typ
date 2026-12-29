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

  content((2.15, 3.88), anchor: "east", text(size: 7.4pt)[参数 (2N)])
  content((2.15, 3.30), anchor: "east", text(size: 7.4pt)[梯度 (2N)])
  content((2.15, 2.45), anchor: "east", align(right, text(size: 7.4pt)[主权重与矩\ (12N)]))

  let cols = (
    (2.4, "DDP", false, false, false, "16N", "7B (P=8): 112 GB", "通信 2N"),
    (5.95, "ZeRO-1", false, false, true, "4N + 12N/P", "7B (P=8): 38.5 GB", "通信 2N"),
    (9.5, "ZeRO-2", false, true, true, "2N + 14N/P", "7B (P=8): 26.3 GB", "通信 2N"),
    (13.05, "ZeRO-3 / FSDP", true, true, true, "16N/P", "7B (P=8): 14.0 GB", "通信 3N"),
  )

  for (x0, title, sp, sg, so, formula, mem_txt, comm_txt) in cols {
    let w = 3.10
    let sw = w / 4
    content((x0 + w / 2, 4.42), text(size: 7.8pt)[#title])

    rect((x0, 3.65), (x0 + w, 4.10), fill: white, stroke: 0.6pt + muted)
    if sp {
      for k in (1, 2, 3) {
        line((x0 + k * sw, 3.65), (x0 + k * sw, 4.10), stroke: (paint: muted, thickness: 0.4pt, dash: "dotted"))
      }
      rect((x0, 3.65), (x0 + sw, 4.10), fill: soft-accent, stroke: 0.8pt + accent)
      content((x0 + sw / 2, 3.88), text(size: 6.5pt, fill: accent)[1/P])
    } else {
      rect((x0, 3.65), (x0 + w, 4.10), fill: soft-ink, stroke: 0.7pt + ink)
      content((x0 + w / 2, 3.88), text(size: 6.8pt)[全量副本])
    }

    rect((x0, 3.08), (x0 + w, 3.53), fill: white, stroke: 0.6pt + muted)
    if sg {
      for k in (1, 2, 3) {
        line((x0 + k * sw, 3.08), (x0 + k * sw, 3.53), stroke: (paint: muted, thickness: 0.4pt, dash: "dotted"))
      }
      rect((x0, 3.08), (x0 + sw, 3.53), fill: soft-accent, stroke: 0.8pt + accent)
      content((x0 + sw / 2, 3.30), text(size: 6.5pt, fill: accent)[1/P])
    } else {
      rect((x0, 3.08), (x0 + w, 3.53), fill: soft-ink, stroke: 0.7pt + ink)
      content((x0 + w / 2, 3.30), text(size: 6.8pt)[全量副本])
    }

    rect((x0, 1.95), (x0 + w, 2.95), fill: white, stroke: 0.6pt + muted)
    if so {
      for k in (1, 2, 3) {
        line((x0 + k * sw, 1.95), (x0 + k * sw, 2.95), stroke: (paint: muted, thickness: 0.4pt, dash: "dotted"))
      }
      rect((x0, 1.95), (x0 + sw, 2.95), fill: soft-accent, stroke: 0.8pt + accent)
      content((x0 + sw / 2, 2.45), text(size: 6.5pt, fill: accent)[1/P])
    } else {
      rect((x0, 1.95), (x0 + w, 2.95), fill: soft-bad, stroke: 0.7pt + bad)
      content((x0 + w / 2, 2.45), text(size: 6.9pt, fill: bad)[全量副本])
    }

    content((x0 + w / 2, 1.56), text(size: 7.4pt, fill: accent)[#formula])
    content((x0 + w / 2, 1.12), text(size: 6.8pt)[#mem_txt])
    content((x0 + w / 2, 0.70), text(size: 6.8pt, fill: muted)[#comm_txt])
  }
  content((9.2, 0.25), text(size: 6.8pt, fill: muted)[填色格表示单张 GPU 常驻持有的分片（以 P=4 示意），虚线格由其余数据并行卡持有])
})
