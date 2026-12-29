#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-gray = rgb("#F2F5F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.0, 0.2), (8.6, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((4.3, 3.66), text(size: 7.8pt, fill: ink)[键值缓存逐层流水 RDMA 传输])

  content((0.3, 2.92), anchor: "west", text(size: 7.0pt, fill: ink)[预填充层])
  content((0.3, 1.98), anchor: "west", text(size: 7.0pt, fill: accent)[RDMA 网卡])

  let layers = ("L0", "L1", "L2", "...", "L31")
  for i in range(5) {
    let x = 2.18 + i * 1.1
    rect((x, 2.68), (x + 0.94, 3.16), radius: 2pt, fill: soft-gray, stroke: 0.8pt + ink)
    content((x + 0.47, 2.92), text(size: 6.7pt)[#layers.at(i)])

    let rx = x + 0.42
    rect((rx, 1.74), (rx + 0.94, 2.22), radius: 2pt, fill: soft-accent, stroke: 0.8pt + accent)
    content((rx + 0.47, 1.98), text(size: 6.6pt, fill: accent)[KV])
    line((x + 0.7, 2.68), (rx + 0.34, 2.22), mark: (end: ">", size: 0.1), stroke: 0.75pt + accent)
  }

  line((7.52, 1.54), (7.94, 1.54), stroke: 1.05pt + bad)
  content((7.73, 1.3), text(size: 6.5pt, fill: bad)[暴露尾段])
  content((4.3, 0.94), text(size: 6.9pt, fill: ink)[4K 词元整包 512 MiB 直传需 10.7 ms])
  content((4.3, 0.5), text(size: 6.9pt, fill: accent)[32 层流水重叠后仅末层暴露约 0.5 ms])

  rect((9.0, 0.2), (16.5, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((12.75, 3.66), text(size: 7.8pt, fill: ink)[速率匹配池配比 (3P : 1D)])

  for p in range(3) {
    let py = 2.72 - p * 0.84
    rect((9.35, py), (12.2, py + 0.58), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
    content((10.77, py + 0.29), text(size: 6.9pt)[预填充卡 P#str(p + 1) (B=1)])
    line((12.2, py + 0.29), (13.45, 2.17), mark: (end: ">", size: 0.11), stroke: 0.85pt + accent)
  }

  rect((13.45, 1.48), (16.15, 2.86), radius: 3pt, fill: soft-accent, stroke: 1.0pt + accent)
  content((14.8, 2.4), text(size: 7.2pt, fill: accent)[解码卡 D1])
  content((14.8, 1.92), text(size: 6.7pt, fill: ink)[聚合批量 B=32])

  content((12.75, 0.52), text(size: 6.9pt, fill: muted)[生产速率匹配消费速率，通量由 52% 升至 98%])
})
