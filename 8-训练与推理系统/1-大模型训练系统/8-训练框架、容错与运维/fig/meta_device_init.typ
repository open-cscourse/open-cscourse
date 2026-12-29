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

  // Left: Naive CPU FP32 instantiation
  rect((0.1, 0.2), (7.6, 5.2), radius: 4pt, fill: soft-bad, stroke: 1.0pt + bad)
  content((3.85, 4.75), text(weight: "bold", fill: bad)[朴素初始化（单机 8 进程并发建全量权重）])

  rect((0.5, 3.1), (7.2, 4.2), radius: 3pt, fill: white, stroke: 0.85pt + bad)
  content((3.85, 3.65), align(center)[单进程主机内存建千亿 FP32 权重\ $8 times 400 "GB" = 3.2 "TB"$ 峰值占用])

  line((3.85, 3.1), (3.85, 2.3), mark: (end: ">"), stroke: 1.0pt + bad)

  rect((0.9, 0.8), (6.8, 2.2), radius: 3pt, fill: rgb("#FFE3E3"), stroke: 1.0pt + bad)
  content((3.85, 1.5), align(center)[超出单机 2 TB 物理主机内存上限\ 尚未迁入 GPU 即触发内存溢出崩溃])

  // Right: Virtual meta device + in-place sharding
  rect((8.6, 0.2), (16.5, 5.2), radius: 4pt, fill: soft-accent, stroke: 1.0pt + accent)
  content((12.55, 4.75), text(weight: "bold", fill: accent)[虚拟元设备延迟构建与就地分片初始化])

  rect((9.1, 3.25), (16.0, 4.25), radius: 3pt, fill: white, stroke: 0.85pt + accent)
  content((12.55, 3.75), align(center)[`meta` 设备仅记录形状与分片元数据\ 主机内存权重分配量 0 GB])

  line((12.55, 3.25), (12.55, 2.45), mark: (end: ">"), stroke: 1.0pt + accent)

  rect((9.1, 1.45), (16.0, 2.45), radius: 3pt, fill: white, stroke: 0.85pt + accent)
  content((12.55, 1.95), align(center)[各卡 HBM 就地分配本地 BF16 分片\ 每卡仅占 25 GB（8 路分片）])

  rect((9.0, 0.45), (16.1, 1.15), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((12.55, 0.8), text(size: 7.8pt)[两步同步：副本初值对齐 + 共享权重对齐])
})
