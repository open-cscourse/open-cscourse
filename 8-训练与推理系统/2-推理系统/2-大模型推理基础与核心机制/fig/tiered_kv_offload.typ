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

  content((3.7, 6.2), text(fill: accent)[四级键值存储层次])

  rect((0.7, 4.95), (6.7, 5.7), radius: 3pt, fill: soft, stroke: 0.9pt + accent)
  content((3.7, 5.32), text(size: 7.1pt)[G1: GPU HBM3 (热页，3.35 TB/s)])

  rect((0.7, 3.8), (6.7, 4.55), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((3.7, 4.17), text(size: 7.1pt)[G2: 主机 DRAM (温页，PCIe / NVLink)])

  rect((0.7, 2.65), (6.7, 3.4), radius: 3pt, fill: rgb("#F8FAFC"), stroke: 0.8pt + ink)
  content((3.7, 3.02), text(size: 7.1pt)[G3: 本地 NVMe SSD (冷页，GDS 直通)])

  rect((0.7, 1.5), (6.7, 2.25), radius: 3pt, fill: slate, stroke: 0.8pt + muted)
  content((3.7, 1.87), text(size: 7.1pt)[G4: 远端分布式键值池 (RDMA 共享)])

  for y in (4.55, 3.4, 2.25) {
    line((3.3, y + 0.4), (3.3, y), mark: (end: ">"), stroke: 0.7pt + muted)
    line((4.1, y), (4.1, y + 0.4), mark: (end: ">"), stroke: 0.7pt + accent)
  }

  content((11.8, 6.2), text(fill: accent)[智能体工具调用空档期的卸载与预取])

  content((7.6, 5.32), text(size: 7.3pt)[HBM])
  rect((8.2, 4.95), (10.0, 5.65), fill: soft, stroke: 0.8pt + accent)
  content((9.1, 5.3), text(size: 7.0pt)[第 1 轮生成])

  rect((10.1, 4.95), (13.9, 5.65), fill: rgb("#FFF5F5"), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  content((12.0, 5.3), text(size: 6.9pt, fill: accent)[腾出 HBM 服务其他请求])

  rect((14.0, 4.95), (15.9, 5.65), fill: soft, stroke: 0.8pt + accent)
  content((14.95, 5.3), text(size: 7.0pt)[第 2 轮续跑])

  content((7.6, 3.0), text(size: 7.3pt)[工具])
  rect((10.0, 2.65), (14.0, 3.35), fill: rgb("#FEF3C7"), stroke: 0.8pt + ink)
  content((12.0, 3.0), text(size: 7.1pt)[外部工具执行 (约 30 s 空档)])

  rect((10.0, 3.8), (14.0, 4.45), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((12.0, 4.12), text(size: 7.0pt)[键值块暂驻主机 DRAM])

  line((9.6, 4.95), (10.5, 4.45), mark: (end: ">"), stroke: 0.8pt + bad)
  content((9.1, 4.6), text(size: 7.0pt, fill: bad)[异步换出])

  line((13.5, 4.45), (14.3, 4.95), mark: (end: ">"), stroke: 0.8pt + accent)
  content((14.8, 4.6), text(size: 7.0pt, fill: accent)[提前预取])

  content((12.0, 1.85), text(size: 7.2pt, fill: muted)[满足“传输耗时 < 重算预填充耗时”时执行异步回载])
})
