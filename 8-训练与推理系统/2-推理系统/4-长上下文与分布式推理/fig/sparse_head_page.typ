#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-gray = rgb("#F3F5F7")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.0, 0.2), (7.6, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((3.8, 3.66), text(size: 7.8pt, fill: ink)[按注意力头静态切分 (DuoAttention)])

  content((0.38, 3.06), anchor: "west", text(size: 7.1pt, fill: accent)[检索头：保留全序列 KV 页])
  for i in range(6) {
    let x = 0.42 + i * 1.12
    rect((x, 2.4), (x + 0.94, 2.82), radius: 2pt, fill: soft-accent, stroke: 0.8pt + accent)
    content((x + 0.47, 2.61), text(size: 6.8pt, fill: ink)[P#str(i)])
  }

  content((0.38, 1.9), anchor: "west", text(size: 7.1pt, fill: ink)[流式头：仅留锚点页与局部页])
  for i in range(6) {
    let x = 0.42 + i * 1.12
    let active = (i == 0 or i >= 4)
    rect(
      (x, 1.24),
      (x + 0.94, 1.66),
      radius: 2pt,
      fill: if active { soft-accent } else { soft-gray },
      stroke: 0.8pt + (if active { accent } else { rgb("#D0D7DE") }),
    )
    content((x + 0.47, 1.45), text(size: 6.8pt, fill: if active { ink } else { muted })[
      #if active { "P" + str(i) } else { "省" }
    ])
  }
  content((3.8, 0.58), text(size: 6.9pt, fill: muted)[离线门控识别头类型，显存降 1.65 至 2.45 倍])

  rect((8.0, 0.2), (16.5, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((12.25, 3.66), text(size: 7.8pt, fill: ink)[按页动态上界筛选 (Quest / LServe)])

  rect((8.35, 2.8), (10.3, 3.28), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((9.32, 3.04), text(size: 7.0pt, fill: ink)[当前查询 q])

  rect((10.95, 2.8), (16.15, 3.28), radius: 3pt, fill: soft-gray, stroke: 0.8pt + muted)
  content((13.55, 3.04), text(size: 6.9pt, fill: ink)[页边界 [k_min, k_max] 算上界])

  line((10.3, 3.04), (10.95, 3.04), mark: (end: ">", size: 0.12), stroke: 0.85pt + accent)

  for i in range(5) {
    let x = 8.45 + i * 1.54
    let hit = (i == 0 or i == 2 or i == 4)
    rect(
      (x, 1.68),
      (x + 1.34, 2.18),
      radius: 2pt,
      fill: if hit { soft-accent } else { soft-gray },
      stroke: 0.8pt + (if hit { accent } else { rgb("#D0D7DE") }),
    )
    content((x + 0.67, 1.93), text(size: 6.8pt, fill: if hit { ink } else { muted })[
      #if hit { "命中 P" + str(i) } else { "跳过 P" + str(i) }
    ])
    if hit {
      line((x + 0.67, 1.68), (12.25, 0.98), mark: (end: ">", size: 0.11), stroke: 0.8pt + accent)
    }
  }

  line((13.55, 2.8), (12.25, 2.22), mark: (end: ">", size: 0.12), stroke: 0.8pt + muted)

  rect((9.25, 0.46), (15.25, 0.96), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((12.25, 0.71), text(size: 7.0pt, fill: ink)[仅搬运 Top-K 键值块进入融合核函数])
})
