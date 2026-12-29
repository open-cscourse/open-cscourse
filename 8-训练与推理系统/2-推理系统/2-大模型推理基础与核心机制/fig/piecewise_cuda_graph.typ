#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FDECEC")
#let slate = rgb("#E2E8F0")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((1.2, 5.75), anchor: "west", text(fill: bad, size: 8.0pt)[同步排程 + 即时执行：主机排程阻塞且上百个细碎算子夹带发射气泡])

  content((1.5, 5.12), text(size: 7.3pt)[CPU])
  rect((2.2, 4.90), (5.0, 5.35), fill: softbad, stroke: 0.7pt + bad)
  content((3.6, 5.12), text(size: 7.1pt, fill: bad)[同步排程与准备])
  for i in range(6) {
    let lx = 5.15 + i * 1.72
    rect((lx, 4.90), (lx + 0.78, 5.35), fill: slate, stroke: 0.6pt + ink)
    content((lx + 0.39, 5.12), text(size: 6.8pt)[发射])
  }

  content((1.5, 4.35), text(size: 7.3pt)[GPU])
  rect((2.2, 4.12), (5.2, 4.58), fill: rgb("#FFF5F5"), stroke: (paint: bad, thickness: 0.6pt, dash: "dashed"))
  content((3.7, 4.35), text(size: 7.1pt, fill: bad)[等待主机空转])
  for i in range(6) {
    let gx = 5.5 + i * 1.72
    rect((gx, 4.12), (gx + 0.92, 4.58), fill: soft, stroke: 0.7pt + accent)
    content((gx + 0.46, 4.35), text(size: 6.8pt)[小核])
  }

  line((1.2, 3.72), (15.8, 3.72), stroke: 0.5pt + slate)

  content((1.2, 3.32), anchor: "west", text(fill: accent, size: 8.0pt)[异步重叠排程 + 按桶分段 CUDA 图：线性归一化段整块重放，动态注意力衔接])

  content((1.5, 2.68), text(size: 7.3pt)[CPU])
  rect((2.2, 2.45), (3.7, 2.90), fill: rgb("#D0EBFF"), stroke: 0.7pt + accent)
  content((2.95, 2.68), text(size: 6.9pt)[图重放 1])
  rect((3.8, 2.45), (5.2, 2.90), fill: slate, stroke: 0.7pt + ink)
  content((4.5, 2.68), text(size: 6.9pt)[注意力])
  rect((5.3, 2.45), (6.8, 2.90), fill: rgb("#D0EBFF"), stroke: 0.7pt + accent)
  content((6.05, 2.68), text(size: 6.9pt)[图重放 2])
  rect((7.0, 2.45), (12.6, 2.90), fill: soft, stroke: 0.7pt + accent)
  content((9.8, 2.68), text(size: 7.0pt, fill: accent)[并行异步排程第 N+2 步 (零同步)])

  content((1.5, 1.82), text(size: 7.3pt)[GPU])
  rect((2.4, 1.56), (7.1, 2.08), fill: soft, stroke: 0.9pt + accent)
  content((4.75, 1.82), text(size: 7.0pt, fill: accent)[分段图 1: Norm + QKV + RoPE])
  rect((7.2, 1.56), (10.3, 2.08), fill: rgb("#FEF3C7"), stroke: 0.9pt + ink)
  content((8.75, 1.82), text(size: 7.0pt)[动态分页注意力])
  rect((10.4, 1.56), (15.4, 2.08), fill: soft, stroke: 0.9pt + accent)
  content((12.9, 1.82), text(size: 7.0pt, fill: accent)[分段图 2: 输出投影 + MLP])

  content((8.6, 1.05), text(size: 7.2pt, fill: muted)[按常见词元桶 (1, 2, 4, ..., 256) 预录制逐词元无状态段，消除核间气泡])
})
