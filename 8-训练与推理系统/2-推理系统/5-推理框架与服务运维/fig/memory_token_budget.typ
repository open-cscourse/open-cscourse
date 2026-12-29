#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_soft = rgb("#E6F4F6")
#let bad_soft = rgb("#FDECEC")
#let panel = rgb("#F5F7F9")
#let border = rgb("#CBD5E1")
#let muted = rgb("#52606D")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Upper half: H100 80 GiB HBM allocation bar
  content((8.4, 5.45), text(weight: "bold")[H100 80 GiB 显存分配账本 (可用水位比例 0.90, 8B GQA 每词元 128 KiB)])

  rect((0.4, 3.65), (3.6, 4.98), fill: panel, stroke: 0.9pt + ink)
  content((2.0, 4.54), text(weight: "bold")[BF16 权重])
  content((2.0, 4.02), text(size: 7.6pt, fill: muted)[16 GiB])

  rect((3.6, 3.65), (5.0, 4.98), fill: white, stroke: 0.9pt + ink)
  content((4.3, 4.54), text(size: 7.8pt, weight: "bold")[工作区])
  content((4.3, 4.02), text(size: 7.5pt, fill: muted)[6 GiB])

  rect((5.0, 3.65), (14.6, 4.98), fill: accent_soft, stroke: 1.1pt + accent)
  content((9.8, 4.56), text(weight: "bold", fill: accent)[分页 KV 缓存池 50 GiB])
  content((9.8, 4.02), text(size: 7.8pt, fill: ink)[容量上限 409,600 词元 (25,600 个 16 词元页)])

  rect((14.6, 3.65), (16.4, 4.98), fill: white, stroke: (paint: muted, thickness: 0.9pt, dash: "dashed"))
  content((15.5, 4.54), text(size: 7.6pt, fill: muted)[余量])
  content((15.5, 4.02), text(size: 7.5pt, fill: muted)[8 GiB])

  // Lower half: max_num_batched_tokens comparison
  content((8.4, 3.05), text(weight: "bold")[单步批词元预算对混合步延迟的约束 (目标 TPOT 上限 50 ms)])

  rect((0.4, 0.35), (8.1, 2.58), radius: 4pt, fill: accent_soft, stroke: 1.0pt + accent)
  content((4.25, 2.15), text(weight: "bold", fill: accent)[适度预算: 2048 词元/步])
  rect((0.8, 1.22), (6.5, 1.78), fill: white, stroke: 0.8pt + accent)
  content((3.65, 1.50), text(size: 7.5pt)[预填充块 1920])
  rect((6.5, 1.22), (7.7, 1.78), fill: accent, stroke: 0.8pt + accent)
  content((7.1, 1.50), text(size: 7.2pt, fill: white)[解码])
  content((4.25, 0.75), text(size: 7.7pt)[单步耗时 46.8 ms, 在途解码满足 50 ms 约束])

  rect((8.7, 0.35), (16.4, 2.58), radius: 4pt, fill: bad_soft, stroke: 1.0pt + bad)
  content((12.55, 2.15), text(weight: "bold", fill: bad)[过大预算: 8192 词元/步])
  rect((9.1, 1.22), (15.4, 1.78), fill: white, stroke: 0.8pt + bad)
  content((12.25, 1.50), text(size: 7.5pt, fill: bad)[长提示整段挤占 8064 词元])
  rect((15.4, 1.22), (16.0, 1.78), fill: bad, stroke: 0.8pt + bad)
  content((12.55, 0.75), text(size: 7.7pt, fill: bad)[单步耗时 187.3 ms, 同批解码尾延迟失控])
})
