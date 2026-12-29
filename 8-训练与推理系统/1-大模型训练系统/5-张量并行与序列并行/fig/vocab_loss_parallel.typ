#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#E6F4F7")
#let soft-bg = rgb("#F4F6F8")
#let bad-bg = rgb("#FFF0F0")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左侧输出隐状态
  rect((0.0, 1.35), (2.2, 3.35), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.1, 2.35), align(center)[末层隐状态\ $(N, h)$\ $N = 4096$])

  // 按词表列切语言模型头
  rect((2.8, 2.55), (6.3, 3.88), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((4.55, 3.215), align(center)[卡 0 词表分片投影\ 对数几率 $(N, V\/T)$])

  rect((2.8, 0.82), (6.3, 2.15), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((4.55, 1.485), align(center)[卡 $i$ 词表分片投影\ 对数几率 $(N, V\/T)$])

  // 禁区提示：免全收集 1 GiB 全词表张量
  rect((1.0, -0.22), (15.8, 0.40), radius: 3pt, fill: bad-bg, stroke: 0.6pt + bad)
  content((8.4, 0.09), text(size: 7.5pt, fill: bad)[免去全收集完整 $(N, V)$ 对数几率（$V = 128256$ 时节省逾 1 GiB 通信与显存）])

  // 本地统计三元组
  rect((6.9, 2.55), (10.65, 3.88), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((8.775, 3.215), align(center)[本地行最大 $m_0$\ 局部指数和与命中项])

  rect((6.9, 0.82), (10.65, 2.15), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((8.775, 1.485), align(center)[本地行最大 $m_i$\ 局部指数和与命中项])

  // 标量级全归约
  rect((11.25, 1.35), (14.05, 3.35), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((12.65, 2.35), align(center)[3 次标量全归约\ 每次仅 $(N, 1)$\ 约 16 KiB])

  // 精确损失合成
  rect((14.6, 1.35), (16.8, 3.35), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.7, 2.35), align(center)[精确损失\ $-x_y + m$\ $+ ln sum e^(x-m)$])

  // 连线
  line((2.2, 2.8), (2.8, 3.215), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((2.2, 1.9), (2.8, 1.485), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((6.3, 3.215), (6.9, 3.215), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((6.3, 1.485), (6.9, 1.485), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((10.65, 3.215), (11.25, 2.75), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((10.65, 1.485), (11.25, 1.95), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((14.05, 2.35), (14.6, 2.35), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
})
