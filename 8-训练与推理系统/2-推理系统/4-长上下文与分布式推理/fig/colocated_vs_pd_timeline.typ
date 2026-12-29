#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFE8E8")
#let soft-gray = rgb("#F1F4F7")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((0.0, 3.12), anchor: "west", text(size: 7.8pt, fill: ink)[同卡混部（无分块）])
  rect((3.5, 2.88), (4.1, 3.36), fill: soft-accent, stroke: 0.8pt + accent)
  content((3.8, 3.12), text(size: 6.8pt)[D1])
  rect((4.15, 2.88), (4.75, 3.36), fill: soft-accent, stroke: 0.8pt + accent)
  content((4.45, 3.12), text(size: 6.8pt)[D2])
  rect((4.8, 2.88), (13.3, 3.36), fill: soft-bad, stroke: 0.9pt + bad)
  content((9.05, 3.12), text(size: 7.2pt, fill: bad)[12K 长预填充抢占 (421 ms)])
  rect((13.35, 2.88), (13.95, 3.36), fill: soft-accent, stroke: 0.8pt + accent)
  content((13.65, 3.12), text(size: 6.8pt)[D3])

  line((9.05, 3.51), (4.45, 3.51), mark: (end: ">", size: 0.11), stroke: 0.8pt + bad)
  line((9.05, 3.51), (13.65, 3.51), mark: (end: ">", size: 0.11), stroke: 0.8pt + bad)
  content((9.05, 3.74), text(size: 7.0pt, fill: bad)[队头阻塞：P99 ITL 达 429.7 ms（通量仅 8%）])

  content((0.0, 2.1), anchor: "west", text(size: 7.8pt, fill: ink)[同卡分块 (512/块)])
  for k in range(5) {
    let x = 3.5 + k * 2.45
    rect((x, 1.86), (x + 1.5, 2.34), fill: soft-bad, stroke: 0.8pt + bad)
    content((x + 0.75, 2.1), text(size: 6.8pt, fill: bad)[P块#str(k + 1)])
    rect((x + 1.5, 1.86), (x + 2.25, 2.34), fill: soft-accent, stroke: 0.8pt + accent)
    content((x + 1.87, 2.1), text(size: 6.8pt)[D])
  }
  content((16.35, 2.1), text(size: 7.1pt, fill: muted)[...x24])
  content((9.9, 1.62), text(size: 6.9pt, fill: bad)[单步拉长至 23.6 ms 越过红线，且长请求 TTFT 恶化至 756.7 ms])

  content((0.0, 1.08), anchor: "west", text(size: 7.8pt, fill: accent)[PD 分离：预填充池])
  rect((3.5, 0.84), (11.3, 1.32), fill: soft-gray, stroke: 0.85pt + ink)
  content((7.4, 1.08), text(size: 7.2pt, fill: ink)[专用卡全速连续预填充 12K 词元])
  rect((11.35, 0.84), (12.95, 1.32), fill: soft-accent, stroke: 0.8pt + accent)
  content((12.15, 1.08), text(size: 6.8pt, fill: accent)[RDMA])

  content((0.0, 0.44), anchor: "west", text(size: 7.8pt, fill: accent)[PD 分离：解码池])
  for j in range(14) {
    let x = 3.5 + j * 0.94
    rect((x, 0.2), (x + 0.82, 0.68), fill: soft-accent, stroke: 0.8pt + accent)
    content((x + 0.41, 0.44), text(size: 6.7pt)[D#str(j + 1)])
  }
  line((12.15, 0.84), (13.2, 0.68), mark: (end: ">", size: 0.1), stroke: 0.85pt + accent)
  content((9.9, -0.04), text(size: 7.0pt, fill: accent)[解码全程无抢占：P99 ITL 稳定 8.8 ms，配比匹配通量达 98%])
})
