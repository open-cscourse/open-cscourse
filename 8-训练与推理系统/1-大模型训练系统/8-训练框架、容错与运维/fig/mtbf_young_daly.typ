#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFF0F0")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left panel: Cluster MTBF decay with scale
  content((3.6, 5.5), text(weight: "bold", fill: ink)[集群规模与无故障间隔 MTBF])
  line((0.8, 0.9), (6.8, 0.9), mark: (end: ">"), stroke: 0.8pt + ink)
  line((0.8, 0.9), (0.8, 4.9), mark: (end: ">"), stroke: 0.8pt + ink)
  content((3.8, 0.25), text(size: 7.8pt, fill: muted)[同步训练总卡数 $N$])
  content((0.2, 5.05), text(size: 7.8pt, fill: muted)[小时])

  // Decay curve: MTBF = MTBF_1 / N
  bezier((1.2, 4.5), (3.6, 2.3), (1.9, 3.3), (2.7, 2.7), stroke: 1.6pt + accent)
  bezier((3.6, 2.3), (6.3, 1.18), (4.5, 1.8), (5.4, 1.35), stroke: 1.6pt + accent)

  circle((1.3, 4.4), radius: 0.1, fill: accent, stroke: none)
  content((2.4, 4.45), text(size: 7.8pt, fill: ink)[$10^3$ 卡: 50 h])

  circle((3.8, 2.2), radius: 0.11, fill: bad, stroke: none)
  content((4.95, 2.55), text(size: 7.8pt, fill: bad)[16384 卡: 3.1 h])

  circle((6.1, 1.22), radius: 0.1, fill: bad, stroke: none)
  content((5.5, 1.65), text(size: 7.8pt, fill: ink)[$10^5$ 卡: 0.5 h])

  // Right panel: Young-Daly optimal checkpoint interval
  content((12.8, 5.5), text(weight: "bold", fill: ink)[Young-Daly 检查点间隔权衡])
  line((9.2, 0.9), (16.4, 0.9), mark: (end: ">"), stroke: 0.8pt + ink)
  line((9.2, 0.9), (9.2, 4.9), mark: (end: ">"), stroke: 0.8pt + ink)
  content((12.8, 0.25), text(size: 7.8pt, fill: muted)[检查点保存间隔 $tau$])
  content((9.2, 5.1), text(size: 7.8pt, fill: muted)[时间损耗率])

  // Save overhead C / tau (dashed accent)
  bezier((9.7, 4.3), (15.8, 1.15), (10.5, 2.0), (13.2, 1.35), stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((15.0, 1.55), text(size: 7.5pt, fill: accent)[保存损耗 $C / tau$])

  // Rollback waste tau / (2M) (dashed muted)
  line((9.6, 1.05), (15.8, 3.85), stroke: (paint: muted, thickness: 1.1pt, dash: "dashed"))
  content((15.0, 4.15), text(size: 7.5pt, fill: muted)[回滚损耗 $tau / (2 M)$])

  // Total loss curve U-shape (solid bad)
  bezier((9.7, 4.55), (12.1, 2.25), (10.3, 2.75), (11.3, 2.25), stroke: 1.6pt + bad)
  bezier((12.1, 2.25), (15.8, 4.15), (13.1, 2.25), (14.6, 3.35), stroke: 1.6pt + bad)

  circle((12.1, 2.25), radius: 0.11, fill: bad, stroke: none)
  line((12.1, 0.9), (12.1, 2.25), stroke: (paint: bad, thickness: 0.8pt, dash: "dotted"))
  rect((10.55, 2.65), (14.25, 3.55), radius: 3pt, fill: soft-bad, stroke: 0.7pt + bad)
  content((12.4, 3.1), text(size: 7.8pt, fill: bad)[$tau^* approx sqrt(2 C dot "MTBF")$])
})
