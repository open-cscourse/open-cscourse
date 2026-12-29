#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft-accent = rgb("#E6F4F6")
#let soft-gray = rgb("#F4F6F8")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Stage 1
  rect((0.1, 3.95), (12.0, 4.95), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((6.05, 4.45), [第一级：单算子与逐层前向反向容差对齐（对比 FP32 基准）])
  rect((12.4, 3.95), (16.5, 4.95), radius: 3pt, fill: white, stroke: 0.75pt + muted)
  content((14.45, 4.45), text(size: 7.8pt, fill: muted)[分钟级拦截核函数错误])

  line((6.05, 3.95), (6.05, 3.45), mark: (end: ">"), stroke: 0.9pt + accent)

  // Stage 2
  rect((0.1, 2.45), (12.0, 3.45), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((6.05, 2.95), [第二级：小模型单卡与多卡混合并行对齐 + 断点保存恢复演练])
  rect((12.4, 2.45), (16.5, 3.45), radius: 3pt, fill: white, stroke: 0.75pt + muted)
  content((14.45, 2.95), text(size: 7.8pt, fill: muted)[核验分片与随机态连续])

  line((6.05, 2.45), (6.05, 1.95), mark: (end: ">"), stroke: 0.9pt + accent)

  // Stage 3
  rect((0.1, 0.95), (12.0, 1.95), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((6.05, 1.45), [第三级：目标规模吞吐扩展率、最坏长度显存水位与杀进程演练])
  rect((12.4, 0.95), (16.5, 1.95), radius: 3pt, fill: white, stroke: 0.75pt + muted)
  content((14.45, 1.45), text(size: 7.8pt, fill: muted)[消除显存碎片与假容错])

  line((6.05, 0.95), (6.05, 0.45), mark: (end: ">"), stroke: 0.9pt + accent)

  // Stage 4
  rect((0.1, -0.55), (12.0, 0.45), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 1.05pt + accent)
  content((6.05, -0.05), text(weight: "bold")[第四级：固定黄金数据数千步损失收敛重合与下游基准探针])
  rect((12.4, -0.55), (16.5, 0.45), radius: 3pt, fill: white, stroke: 0.75pt + accent)
  content((14.45, -0.05), text(size: 7.8pt, fill: accent)[拦截低精度归约漂移])
})
