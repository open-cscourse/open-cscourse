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

  // 左侧：两侧内核差异来源
  rect((0.2, 4.0), (5.6, 5.7), radius: 4pt, fill: neutral_bg, stroke: 0.9pt + ink)
  content((2.9, 5.15), text(weight: "bold")[推理引擎核函数])
  content((2.9, 4.45), text(size: 7.6pt)[分页注意力 + 低精度解码])

  rect((0.2, 1.3), (5.6, 3.0), radius: 4pt, fill: neutral_bg, stroke: 0.9pt + ink)
  content((2.9, 2.45), text(weight: "bold")[训练引擎核函数])
  content((2.9, 1.75), text(size: 7.6pt)[序列打包 + MoE 路由抖动])

  rect((6.3, 2.75), (8.7, 4.25), radius: 4pt, fill: bad_bg, stroke: 0.9pt + bad)
  content((7.5, 3.75), text(size: 7.6pt, weight: "bold", fill: bad)[微差累积])
  content((7.5, 3.15), text(size: 7.5pt)[$delta_t$ 逐词叠加])

  line((5.6, 4.85), (6.3, 3.8), mark: (end: ">"), stroke: 0.9pt + ink)
  line((5.6, 2.15), (6.3, 3.2), mark: (end: ">"), stroke: 0.9pt + ink)

  // 右侧：重要性比随序列长度演化坐标系
  line((9.6, 1.3), (16.3, 1.3), mark: (end: ">"), stroke: 0.9pt + ink)
  line((9.6, 1.3), (9.6, 5.8), mark: (end: ">"), stroke: 0.9pt + ink)
  content((13.0, 0.75), text(size: 7.6pt)[思维链词元位置 $t$ (1 → 2048)])
  content((10.9, 5.95), text(size: 7.6pt)[累积重要性比])

  // 信赖域安全带
  rect((9.65, 1.9), (16.1, 2.65), fill: accent_bg, stroke: none)
  line((9.6, 2.28), (16.1, 2.28), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  // 指数发散红线
  bezier((9.7, 2.28), (15.6, 5.5), (12.4, 2.4), (14.2, 3.4), stroke: 1.4pt + bad)
  content((13.2, 4.9), text(size: 7.6pt, weight: "bold", fill: bad)[朴素乘积指数发散])

  // 对齐与截断后稳定蓝线
  line((9.7, 2.28), (11.2, 2.36), (12.7, 2.22), (14.3, 2.34), (16.0, 2.26), stroke: 1.4pt + accent)
  content((13.2, 1.6), text(size: 7.5pt, fill: accent)[FP32 头 + 路由重放 + TIS 截断])
})
