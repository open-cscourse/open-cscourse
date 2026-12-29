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

  content((8.3, 5.35), text(size: 8.2pt)[H100 SXM 80 GB 显存容量划分（8B GQA 模型，BF16 精度）])

  rect((1.0, 4.35), (3.88, 5.02), fill: slate, stroke: 0.8pt + ink)
  rect((3.88, 4.35), (4.60, 5.02), fill: rgb("#FEF3C7"), stroke: 0.8pt + ink)
  rect((4.60, 4.35), (15.6, 5.02), fill: soft, stroke: 0.9pt + accent)

  content((2.44, 4.68), text(size: 7.6pt)[权重 16 GB])
  content((4.24, 4.02), text(size: 7.0pt, fill: muted)[缓冲 4 GB])
  line((4.24, 4.18), (4.24, 4.35), stroke: 0.6pt + muted)
  content((10.1, 4.68), text(size: 7.8pt, fill: accent)[可用键值缓存池 60 GB（决定最大并发路数）])

  rect((1.0, 0.85), (7.2, 3.65), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.8pt + muted)
  content((4.1, 3.28), text(fill: accent, size: 8.0pt)[单词元全层键值单价])
  content((4.1, 2.70), text(size: 7.4pt)[2 (K+V) × 32 层 × 8 头 × 128 维 × 2 B])
  content((4.1, 2.15), text(size: 7.8pt, fill: ink)[总计 131072 B = 128 KiB / 词元])
  line((1.4, 1.75), (6.8, 1.75), stroke: 0.5pt + slate)
  content((4.1, 1.32), text(size: 7.3pt, fill: muted)[16 词元块 = 2 MiB，4096 上下文 = 512 MiB])

  content((11.7, 3.60), text(size: 7.8pt)[4096 上下文并发键值占用对比])
  line((7.8, 1.05), (15.6, 1.05), stroke: 0.8pt + ink)

  line((7.8, 3.05), (15.5, 3.05), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((9.0, 3.28), text(size: 7.2pt, fill: bad)[60 GB 池上限])

  rect((8.3, 1.05), (9.6, 1.32), fill: soft, stroke: 0.8pt + accent)
  content((8.95, 1.56), text(size: 7.3pt)[8 GiB])
  content((8.95, 0.72), text(size: 7.3pt)[GQA 16路])

  rect((10.8, 1.05), (12.1, 3.05), fill: soft, stroke: 0.8pt + accent)
  content((11.45, 2.76), text(size: 7.3pt, fill: accent)[60 GiB])
  content((11.45, 0.72), text(size: 7.3pt)[GQA 120路])

  rect((13.3, 1.05), (14.6, 3.22), fill: softbad, stroke: 0.8pt + bad)
  content((13.95, 2.76), text(size: 7.3pt, fill: bad)[64 GiB])
  content((13.95, 0.72), text(size: 7.3pt, fill: bad)[MHA 32路超限])
})
