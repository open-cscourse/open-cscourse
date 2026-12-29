#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFF0F0")
#let soft-gray = rgb("#F4F6F8")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Column headers
  content((2.4, 5.45), text(weight: "bold", fill: ink)[异常类别])
  content((8.3, 5.45), text(weight: "bold", fill: ink)[定位信号])
  content((14.2, 5.45), text(weight: "bold", fill: ink)[自动处置])

  // Row 1: Explicit crash
  rect((0.1, 3.8), (4.7, 5.0), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((2.4, 4.4), align(center)[显式崩溃\ Xid 报错或进程退出])

  line((4.7, 4.4), (5.7, 4.4), mark: (end: ">"), stroke: 0.9pt + ink)

  rect((5.7, 3.8), (10.9, 5.0), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((8.3, 4.4), align(center)[日志时间戳对齐\ 定位首发故障节点])

  line((10.9, 4.4), (11.9, 4.4), mark: (end: ">"), stroke: 0.9pt + accent)

  rect((11.9, 3.8), (16.5, 5.0), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((14.2, 4.4), align(center)[热备节点替换\ 弹性重会合续训])

  // Row 2: Gray failure / straggler
  rect((0.1, 2.05), (4.7, 3.25), radius: 3pt, fill: rgb("#FFF9DB"), stroke: 0.85pt + rgb("#D97706"))
  content((2.4, 2.65), align(center)[灰色慢节点\ 降频或链路重传])

  line((4.7, 2.65), (5.7, 2.65), mark: (end: ">"), stroke: 0.9pt + rgb("#D97706"))

  rect((5.7, 2.05), (10.9, 3.25), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((8.3, 2.65), align(center)[张量活跃度 OFU 骤降\ 通信 p99 与矩阵探测])

  line((10.9, 2.65), (11.9, 2.65), mark: (end: ">"), stroke: 0.9pt + accent)

  rect((11.9, 2.05), (16.5, 3.25), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((14.2, 2.65), align(center)[隔离慢卡或慢链路\ 平滑迁移作业])

  // Row 3: Silent data corruption / spike
  rect((0.1, 0.3), (4.7, 1.5), radius: 3pt, fill: soft-bad, stroke: 0.9pt + bad)
  content((2.4, 0.9), align(center)[静默损坏与尖峰\ 算错值或毒化数据])

  line((4.7, 0.9), (5.7, 0.9), mark: (end: ">"), stroke: 0.9pt + bad)

  rect((5.7, 0.3), (10.9, 1.5), radius: 3pt, fill: soft-bad, stroke: 0.85pt + bad)
  content((8.3, 0.9), align(center)[梯度范数偏离 $> 7 sigma$\ 确定性算子自检])

  line((10.9, 0.9), (11.9, 0.9), mark: (end: ">"), stroke: 0.9pt + bad)

  rect((11.9, 0.3), (16.5, 1.5), radius: 3pt, fill: soft-bad, stroke: 0.85pt + bad)
  content((14.2, 0.9), align(center)[回滚并跳过问题批次\ 复发则下线劣质卡])
})
