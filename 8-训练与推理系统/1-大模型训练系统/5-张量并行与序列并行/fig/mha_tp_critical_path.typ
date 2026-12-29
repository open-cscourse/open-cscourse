#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#E6F4F7")
#let soft-bg = rgb("#F4F6F8")
#let bad-bg = rgb("#FFF0F0")
#let muted = rgb("#52606D")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((0.0, 4.38), anchor: "west", text(size: 7.8pt, fill: accent)[注意力子层（约束：$T <= N_("kv")$，每卡持有完整键值头组）])

  rect((0.0, 2.98), (2.15, 4.02), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.075, 3.50), align(center)[层归一化\ 复制 $(b s, h)$])

  rect((2.6, 2.98), (4.0, 4.02), radius: 3pt, fill: bad-bg, stroke: 0.8pt + bad)
  content((3.3, 3.50), align(center)[算子 $f$\ 反通 1])

  rect((4.45, 2.98), (7.25, 4.02), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((5.85, 3.50), align(center)[按头列切\ $W_Q, W_K, W_V$])

  rect((7.7, 2.98), (10.65, 4.02), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((9.175, 3.50), align(center)[本地分头注意力\ $N_h \/ T$ 头零通信])

  rect((11.1, 2.98), (13.35, 4.02), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((12.225, 3.50), align(center)[行切 $W_O$\ 部分和])

  rect((13.8, 2.98), (16.7, 4.02), radius: 3pt, fill: bad-bg, stroke: 0.9pt + bad)
  content((15.25, 3.50), align(center)[算子 $g$ 全归约\ 前通 1 + 残差])

  line((2.15, 3.50), (2.6, 3.50), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((4.0, 3.50), (4.45, 3.50), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((7.25, 3.50), (7.7, 3.50), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((10.65, 3.50), (11.1, 3.50), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((13.35, 3.50), (13.8, 3.50), stroke: 0.85pt + bad, mark: (end: ">", size: 0.15))

  line((15.25, 2.98), (15.25, 2.48), (-0.42, 2.48), (-0.42, 1.17), (0.0, 1.17), stroke: (paint: muted, thickness: 0.75pt, dash: "dashed"), mark: (end: ">", size: 0.15))

  content((0.0, 2.02), anchor: "west", text(size: 7.8pt, fill: accent)[前馈子层（单层合计：前向 2 次全归约 + 反向 2 次全归约 = 4 次关键路径同步）])

  rect((0.0, 0.65), (2.15, 1.69), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.075, 1.17), align(center)[层归一化\ 复制 $(b s, h)$])

  rect((2.6, 0.65), (4.0, 1.69), radius: 3pt, fill: bad-bg, stroke: 0.8pt + bad)
  content((3.3, 1.17), align(center)[算子 $f$\ 反通 2])

  rect((4.45, 0.65), (7.25, 1.69), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((5.85, 1.17), align(center)[列切升维投影\ $W_("up"), W_("gate")$])

  rect((7.7, 0.65), (10.65, 1.69), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((9.175, 1.17), align(center)[逐元素门控激活\ 本地计算零通信])

  rect((11.1, 0.65), (13.35, 1.69), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((12.225, 1.17), align(center)[行切 $W_("down")$\ 部分和])

  rect((13.8, 0.65), (16.7, 1.69), radius: 3pt, fill: bad-bg, stroke: 0.9pt + bad)
  content((15.25, 1.17), align(center)[算子 $g$ 全归约\ 前通 2 + 残差])

  line((2.15, 1.17), (2.6, 1.17), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((4.0, 1.17), (4.45, 1.17), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((7.25, 1.17), (7.7, 1.17), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((10.65, 1.17), (11.1, 1.17), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((13.35, 1.17), (13.8, 1.17), stroke: 0.85pt + bad, mark: (end: ">", size: 0.15))
})
