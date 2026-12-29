#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#E6F4F7")
#let soft-bg = rgb("#F4F6F8")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.0, 0.35), (8.15, 4.15), radius: 4pt, fill: rgb("#FAFCFD"), stroke: 0.8pt + accent)
  content((4.075, 3.82), text(size: 8.2pt, fill: accent)[环形注意力（传键值块 + 在线指数归约）])

  let nodes = ((2.0, 2.92), (6.15, 2.92), (6.15, 1.62), (2.0, 1.62))
  let names = ("卡 0: Q₀", "卡 1: Q₁", "卡 2: Q₂", "卡 3: Q₃")
  for i in range(4) {
    let (nx, ny) = nodes.at(i)
    rect((nx - 1.1, ny - 0.35), (nx + 1.1, ny + 0.35), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
    content((nx, ny), text(size: 7.7pt)[#names.at(i)])
  }

  line((3.1, 2.92), (5.05, 2.92), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  content((4.075, 3.20), text(size: 7.1pt, fill: bad)[传 $K, V$])
  line((6.15, 2.57), (6.15, 1.97), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  line((5.05, 1.62), (3.1, 1.62), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  content((4.075, 1.33), text(size: 7.1pt, fill: bad)[计算重叠])
  line((2.0, 1.97), (2.0, 2.57), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))

  content((4.075, 0.72), text(size: 7.4pt, fill: ink)[无头数上限；需首尾对称混排均衡因果掩码])

  rect((8.85, 0.35), (17.2, 4.15), radius: 4pt, fill: rgb("#FAFCFD"), stroke: 0.8pt + ink)
  content((13.025, 3.82), text(size: 8.2pt, fill: ink)[全对全头转置（DeepSpeed-Ulysses）])

  rect((9.25, 2.02), (11.35, 3.30), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((10.3, 2.66), align(center, text(size: 7.4pt)[按序列切\ $(s\/P, H)$\ 全部头]))

  rect((11.975, 2.02), (14.075, 3.30), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((13.025, 2.66), align(center, text(size: 7.4pt)[按头切分\ $(s, H\/P)$\ 完整序列]))

  rect((14.7, 2.02), (16.8, 3.30), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.75, 2.66), align(center, text(size: 7.4pt)[按序列切\ $(s\/P, H)$\ 还原输出]))

  line((11.35, 2.66), (11.975, 2.66), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  content((11.66, 3.52), text(size: 7.0pt, fill: bad)[全对全])

  line((14.075, 2.66), (14.7, 2.66), stroke: 0.85pt + bad, mark: (end: ">", size: 0.14))
  content((14.39, 3.52), text(size: 7.0pt, fill: bad)[全对全])

  content((13.025, 1.42), text(size: 7.4pt, fill: accent)[本地直接运行标准整序列快注意力核函数])
  content((13.025, 0.72), text(size: 7.4pt, fill: bad)[硬约束：并行度 $P <= N_("kv")$（受键值头数限制）])
})
