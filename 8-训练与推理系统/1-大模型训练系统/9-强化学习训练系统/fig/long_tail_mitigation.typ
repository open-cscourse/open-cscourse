#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let accent_bg = rgb("#E6F4F7")
#let ink = rgb("#1F2D3A")
#let muted = rgb("#5C6F82")
#let bad = rgb("#C92A2A")
#let bad_bg = rgb("#FDECEC")
#let neutral_bg = rgb("#F4F6F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左半：朴素同步屏障
  content((3.9, 6.2), text(weight: "bold", fill: bad)[朴素同步采样：10% 超长样本拖住全组])

  // W1
  content((0.5, 5.1), text(size: 7.8pt)[实例 1])
  rect((1.2, 4.7), (2.7, 5.5), fill: accent_bg, stroke: 0.8pt + accent)
  rect((2.7, 4.7), (7.4, 5.5), fill: bad_bg, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"))
  content((5.05, 5.1), text(size: 7.5pt, fill: bad)[空转等待屏障])

  // W2
  content((0.5, 3.9), text(size: 7.8pt)[实例 2])
  rect((1.2, 3.5), (3.4, 4.3), fill: accent_bg, stroke: 0.8pt + accent)
  rect((3.4, 3.5), (7.4, 4.3), fill: bad_bg, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"))
  content((5.4, 3.9), text(size: 7.5pt, fill: bad)[空转等待屏障])

  // W3
  content((0.5, 2.7), text(size: 7.8pt)[实例 3])
  rect((1.2, 2.3), (2.9, 3.1), fill: accent_bg, stroke: 0.8pt + accent)
  rect((2.9, 2.3), (7.4, 3.1), fill: bad_bg, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"))
  content((5.15, 2.7), text(size: 7.5pt, fill: bad)[空转等待屏障])

  // W4 长尾
  content((0.5, 1.5), text(size: 7.8pt)[实例 4])
  rect((1.2, 1.1), (7.4, 1.9), fill: accent_bg, stroke: 1pt + accent)
  content((4.3, 1.5), text(size: 7.6pt)[超长思维链回答 (9600 词元)])

  line((7.4, 0.8), (7.4, 5.8), stroke: 1.2pt + bad)
  content((4.3, 0.35), text(size: 7.6pt, fill: bad)[同步屏障 (有效利用率仅 27%)])

  // 右半：动态队列 + 跨轮截断续写
  content((12.5, 6.2), text(weight: "bold", fill: accent)[动态拉取 + 跨轮截断续写 (消除气泡)])

  // 步 t 与步 t+1
  rect((9.0, 4.7), (10.7, 5.5), fill: accent_bg, stroke: 0.8pt + accent)
  rect((10.7, 4.7), (12.5, 5.5), fill: accent_bg, stroke: 0.8pt + accent)
  rect((12.9, 4.7), (14.8, 5.5), fill: accent_bg, stroke: 0.8pt + accent)
  rect((14.8, 4.7), (16.4, 5.5), fill: accent_bg, stroke: 0.8pt + accent)

  rect((9.0, 3.5), (11.2, 4.3), fill: accent_bg, stroke: 0.8pt + accent)
  rect((11.2, 3.5), (12.5, 4.3), fill: accent_bg, stroke: 0.8pt + accent)
  rect((12.9, 3.5), (14.6, 4.3), fill: accent_bg, stroke: 0.8pt + accent)
  rect((14.6, 3.5), (16.4, 4.3), fill: accent_bg, stroke: 0.8pt + accent)

  rect((9.0, 2.3), (10.8, 3.1), fill: accent_bg, stroke: 0.8pt + accent)
  rect((10.8, 2.3), (12.5, 3.1), fill: accent_bg, stroke: 0.8pt + accent)
  rect((12.9, 2.3), (15.1, 3.1), fill: accent_bg, stroke: 0.8pt + accent)
  rect((15.1, 2.3), (16.4, 3.1), fill: accent_bg, stroke: 0.8pt + accent)

  // W4 跨轮截断续写
  rect((9.0, 1.1), (12.5, 1.9), fill: neutral_bg, stroke: 1pt + ink)
  content((10.75, 1.5), text(size: 7.5pt)[超长前段 (截断)])
  rect((12.9, 1.1), (16.4, 1.9), fill: neutral_bg, stroke: 1pt + ink)
  content((14.65, 1.5), text(size: 7.5pt)[保留 KV 下轮续写])
  line((12.5, 1.5), (12.9, 1.5), mark: (end: ">"), stroke: 1pt + bad)

  line((12.7, 0.8), (12.7, 5.8), stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((10.75, 0.35), text(size: 7.6pt, fill: accent)[第 t 步预算])
  content((14.65, 0.35), text(size: 7.6pt, fill: accent)[第 t+1 步预算])
})
