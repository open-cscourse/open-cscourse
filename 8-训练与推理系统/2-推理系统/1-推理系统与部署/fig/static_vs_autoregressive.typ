#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F7")
#let softbad = rgb("#FFF5F5")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left card: Static-graph vision/recommendation
  rect((0.0, 0.0), (8.25, 6.4), radius: 4pt, fill: soft, stroke: 0.9pt + accent)
  content((4.12, 5.85), text(weight: "bold", fill: accent)[传统静态图推理 (视觉 / 推荐)])

  rect((0.5, 4.35), (7.75, 5.3), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((4.12, 4.82), text(size: 7.8pt)[固定或分桶形状: [B, 3, 224, 224]])

  rect((0.5, 2.75), (7.75, 3.95), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((4.12, 3.55), text(size: 7.8pt, weight: "bold")[单次前向从头到尾跑完静态图])
  content((4.12, 3.05), text(size: 7.4pt, fill: muted)[整图融合 + 静态分块搜索一次定型])

  rect((0.5, 0.5), (7.75, 2.35), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((4.12, 1.95), text(size: 7.8pt, weight: "bold")[激活内存恒定 O(1) 乒乓复用])
  rect((1.0, 0.8), (4.0, 1.5), radius: 2pt, fill: soft, stroke: 0.6pt + accent)
  content((2.5, 1.15), text(size: 7.4pt)[Buffer A 固定偏移])
  rect((4.25, 0.8), (7.25, 1.5), radius: 2pt, fill: soft, stroke: 0.6pt + accent)
  content((5.75, 1.15), text(size: 7.4pt)[Buffer B 固定偏移])

  // Right card: Autoregressive LLM
  rect((8.95, 0.0), (17.2, 6.4), radius: 4pt, fill: softbad, stroke: 0.9pt + bad)
  content((13.07, 5.85), text(weight: "bold", fill: bad)[大模型自回归生成 (8B GQA, 16 GB)])

  rect((9.45, 4.35), (16.7, 5.3), radius: 3pt, fill: white, stroke: 0.7pt + bad)
  content((13.07, 4.82), text(size: 7.8pt)[变长提示词 + 逐词元动态循环解码])

  rect((9.45, 2.75), (16.7, 3.95), radius: 3pt, fill: white, stroke: 0.7pt + bad)
  content((13.07, 3.55), text(size: 7.8pt, weight: "bold")[每步形状递增、请求生成长度未知])
  content((13.07, 3.05), text(size: 7.4pt, fill: muted)[需迭代级连续批处理与动态离队])

  rect((9.45, 0.5), (16.7, 2.35), radius: 3pt, fill: white, stroke: 0.7pt + bad)
  content((13.07, 1.95), text(size: 7.8pt, weight: "bold", fill: bad)[KV 缓存随步数线性增长 (128 KiB/词元)])
  for k in range(0, 5) {
    let x0 = 9.9 + k * 1.25
    rect((x0, 0.8), (x0 + 1.05, 1.5), radius: 2pt, fill: rgb("#FECACA"), stroke: 0.6pt + bad)
    content((x0 + 0.52, 1.15), text(size: 7pt)[t#str(k + 1)])
  }
  content((16.25, 1.15), text(size: 8pt, weight: "bold", fill: bad)[...])
})
