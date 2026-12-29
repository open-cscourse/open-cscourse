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

  // Top lane: Synchronous disk checkpointing
  content((0.1, 4.85), anchor: "west", text(weight: "bold", fill: bad)[同步阻塞落盘（GPU 空转等待并行文件系统写入）])

  rect((0.1, 3.55), (3.7, 4.45), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((1.9, 4.0), [训练步 $t$])

  rect((3.85, 3.55), (11.65, 4.45), radius: 3pt, fill: soft-bad, stroke: 1.0pt + bad)
  content((7.75, 4.0), text(fill: bad)[GPU 停顿等待落盘（40 s 至 700 s）])

  rect((11.8, 3.55), (15.6, 4.45), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((13.7, 4.0), [训练步 $t + 1$])

  // Bottom lane: Two-stage asynchronous checkpointing
  content((0.1, 2.75), anchor: "west", text(weight: "bold", fill: accent)[两阶段异步分片检查点（主机固定内存快拷 + 后台落盘）])

  rect((0.1, 1.55), (3.7, 2.4), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((1.9, 1.97), [训练步 $t$])

  rect((3.85, 1.55), (5.55, 2.4), radius: 3pt, fill: rgb("#FFF9DB"), stroke: 0.9pt + rgb("#D97706"))
  content((4.7, 1.97), text(size: 7.6pt)[快拷 3 s])

  rect((5.7, 1.55), (9.9, 2.4), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((7.8, 1.97), [训练步 $t + 1$（立即放行）])

  rect((10.05, 1.55), (14.25, 2.4), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((12.15, 1.97), [训练步 $t + 2$])

  // Background I/O worker bar
  rect((5.5, 0.2), (15.6, 1.05), radius: 3pt, fill: soft-gray, stroke: (paint: muted, thickness: 0.8pt, dash: "dashed"))
  content((10.55, 0.62), text(size: 7.8pt, fill: ink)[后台进程异步刷入本地 NVMe 与并行文件系统])

  line((4.7, 1.55), (5.5, 0.62), mark: (end: ">"), stroke: 0.85pt + accent)
  line((0.1, -0.15), (16.0, -0.15), mark: (end: ">"), stroke: 0.8pt + muted)
  content((15.3, -0.45), text(size: 7.5pt, fill: muted)[墙钟时间])
})
