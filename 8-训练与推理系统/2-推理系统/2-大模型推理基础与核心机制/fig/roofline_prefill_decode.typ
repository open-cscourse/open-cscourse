#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FDECEC")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((1.8, 1.05), (9.8, 4.75), fill: softbad, stroke: none)
  rect((9.8, 1.05), (15.8, 4.75), fill: soft, stroke: none)

  content((5.8, 4.42), text(fill: bad, size: 7.5pt)[显存带宽受限区 (3.35 TB/s)])
  content((12.8, 4.42), text(fill: accent, size: 7.5pt)[峰值算力受限区 (989 TFLOP/s)])

  line((1.8, 1.05), (16.1, 1.05), mark: (end: ">"), stroke: 0.8pt + ink)
  line((1.8, 1.05), (1.8, 5.25), mark: (end: ">"), stroke: 0.8pt + ink)

  content((9.0, 0.38), text(size: 7.8pt)[算术强度 (FLOP/B，对数坐标)])
  content((0.65, 3.05), angle: 90deg, text(size: 7.8pt)[可达算力 (TFLOP/s)])

  for (x, lbl) in ((2.4, "1"), (5.2, "8"), (7.0, "32"), (9.8, "295"), (13.8, "2048")) {
    line((x, 1.05), (x, 0.92), stroke: 0.6pt + ink)
    content((x, 0.72), text(size: 7.2pt)[#lbl])
  }
  for (y, lbl) in ((1.45, "3.4"), (2.72, "107"), (3.95, "989")) {
    line((1.8, y), (1.65, y), stroke: 0.6pt + ink)
    content((1.2, y), text(size: 7.2pt)[#lbl])
  }

  line((2.4, 1.45), (9.8, 3.95), stroke: 1.8pt + bad)
  line((9.8, 3.95), (15.5, 3.95), stroke: 1.8pt + accent)
  line((9.8, 1.05), (9.8, 4.82), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))
  content((9.8, 5.05), text(size: 7.3pt, fill: ink)[屋顶线拐点 295 FLOP/B])

  circle((2.4, 1.45), radius: 0.11, fill: bad, stroke: white + 0.8pt)
  content((2.8, 1.38), anchor: "west", text(fill: bad, size: 7.4pt)[单流解码 b=1 (约 4.8 ms/步)])

  circle((7.0, 3.00), radius: 0.11, fill: bad, stroke: white + 0.8pt)
  content((5.2, 3.48), text(fill: ink, size: 7.4pt)[批解码 b=32 (摊薄权重读取)])
  line((2.55, 1.70), (6.55, 3.03), mark: (end: ">"), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))

  circle((13.8, 3.82), radius: 0.12, fill: accent, stroke: white + 0.8pt)
  content((12.8, 3.35), text(fill: accent, size: 7.4pt)[预填充 s=2048 (决定 TTFT)])
})
