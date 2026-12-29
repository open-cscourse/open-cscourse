#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_bg = rgb("#E6F4F6")
#let bad_bg = rgb("#FFF0F0")
#let panel = rgb("#F8FAFC")
#let muted = rgb("#475569")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 顶层四步定量选型流水线
  rect((0.0, 2.35), (3.85, 4.55), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((1.925, 3.45), align(center)[
    1. 定机内 T <= 8 \
    #text(size: 7.3pt, fill: ink)[装下单层激活] \
    #text(size: 7.2pt, fill: accent)[TP 比值 < 1.0]
  ])

  line((3.85, 3.45), (4.45, 3.45), stroke: (paint: accent, thickness: 1.3pt), mark: (end: ">", fill: accent))

  rect((4.45, 2.35), (8.3, 4.55), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 1.0pt))
  content((6.375, 3.45), align(center)[
    2. 定跨机 P \
    #text(size: 7.3pt, fill: ink)[装下常驻状态] \
    #text(size: 7.2pt, fill: muted)[PP 比值 << 0.1]
  ])

  line((8.3, 3.45), (8.9, 3.45), stroke: (paint: ink, thickness: 1.3pt), mark: (end: ">", fill: ink))

  rect((8.9, 2.35), (12.75, 4.55), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 1.0pt))
  content((10.825, 3.45), align(center)[
    3. 剩余卡归 D \
    #text(size: 7.3pt, fill: ink)[D = N / (T × P)] \
    #text(size: 7.2pt, fill: muted)[配 ZeRO-1 分片]
  ])

  line((12.75, 3.45), (13.35, 3.45), stroke: (paint: accent, thickness: 1.3pt), mark: (end: ">", fill: accent))

  rect((13.35, 2.35), (17.2, 4.55), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.1pt))
  content((15.275, 3.45), align(center)[
    #text(fill: white)[4. 调微批 m 与 v] \
    #text(size: 7.3pt, fill: white)[凑齐全局批 G] \
    #text(size: 7.2pt, fill: white)[气泡率 < 10%]
  ])

  // 底层两栏校验结论
  rect((0.0, 0.15), (8.3, 1.85), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.9pt))
  content((4.15, 1.0), align(center)[
    越界惩罚：T = 16 跨出单节点 \
    #text(size: 7.3pt, fill: bad)[TP 比值升至 10.3，MFU 跌破 15%]
  ])

  rect((8.9, 0.15), (17.2, 1.85), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.0pt))
  content((13.05, 1.0), align(center)[
    1024 卡 300B 最优：T=8, P=8, D=16 \
    #text(size: 7.3pt, fill: accent)[显存 66.1 GB，气泡 5.5%，MFU 46.8%]
  ])
})
