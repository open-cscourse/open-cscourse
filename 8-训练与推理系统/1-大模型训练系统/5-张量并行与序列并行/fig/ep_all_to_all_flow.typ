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

  rect((0.0, 2.48), (3.05, 3.68), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.525, 3.08), align(center)[卡 0 本地词元\ 门控选 top-$k$])

  rect((0.0, 0.88), (3.05, 2.08), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.525, 1.48), align(center)[卡 1 本地词元\ 门控选 top-$k$])

  rect((3.75, 0.88), (6.0, 3.68), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((4.875, 2.28), align(center)[全对全派发\ 按目标专家\ 重排词元])

  rect((6.7, 2.42), (11.0, 3.74), radius: 3pt, fill: bad-bg, stroke: 0.9pt + bad)
  content((8.85, 3.08), align(center)[卡 0 热门专家 $E_0$\ 词元聚集（同步栅栏）])

  rect((6.7, 0.88), (11.0, 2.08), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((8.85, 1.48), align(center)[卡 1 冷门专家 $E_1$\ 分组矩阵乘计算])

  rect((11.7, 0.88), (13.95, 3.68), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((12.825, 2.28), align(center)[全对全回收\ 按原卡槽位\ 送回结果])

  rect((14.65, 2.48), (17.25, 3.68), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.95, 3.08), align(center)[卡 0 门控加权\ 还原序列顺序])

  rect((14.65, 0.88), (17.25, 2.08), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.95, 1.48), align(center)[卡 1 门控加权\ 还原序列顺序])

  line((3.05, 3.08), (3.75, 3.08), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((3.05, 2.82), (3.75, 1.74), stroke: 0.7pt + muted, mark: (end: ">", size: 0.14))
  line((3.05, 1.74), (3.75, 2.82), stroke: 0.7pt + muted, mark: (end: ">", size: 0.14))
  line((3.05, 1.48), (3.75, 1.48), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))

  line((6.0, 3.08), (6.7, 3.08), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  line((6.0, 1.48), (6.7, 1.48), stroke: 0.8pt + accent, mark: (end: ">", size: 0.14))

  line((11.0, 3.08), (11.7, 3.08), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  line((11.0, 1.48), (11.7, 1.48), stroke: 0.8pt + accent, mark: (end: ">", size: 0.14))

  line((13.95, 3.08), (14.65, 3.08), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((13.95, 2.82), (14.65, 1.74), stroke: 0.7pt + muted, mark: (end: ">", size: 0.14))
  line((13.95, 1.74), (14.65, 2.82), stroke: 0.7pt + muted, mark: (end: ">", size: 0.14))
  line((13.95, 1.48), (14.65, 1.48), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))

  content((8.85, 0.34), text(size: 7.5pt, fill: ink)[整组步进取决于最慢专家：需靠容量因子上限与均衡偏置抑制倾斜])
})
