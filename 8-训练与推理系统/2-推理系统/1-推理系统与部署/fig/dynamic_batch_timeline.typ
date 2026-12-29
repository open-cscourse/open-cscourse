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

  // Arrival markers at top
  content((2.1, 5.25), anchor: "east", text(weight: "bold")[请求到达])
  let arr_x = (2.6, 3.12, 3.64, 4.16, 11.3)
  for i in range(0, 5) {
    let x = arr_x.at(i)
    line((x, 5.55), (x, 4.95), stroke: 0.9pt + ink, mark: (end: ">"))
    content((x, 5.8), text(size: 7.2pt)[R#str(i + 1)])
  }
  content((5.7, 5.8), text(size: 7.3pt, fill: muted)[(突发 4 请求)])
  content((12.85, 5.8), text(size: 7.3pt, fill: muted)[(低谷稀疏请求)])

  // Row 1: Serial B=1
  content((2.1, 4.0), anchor: "east", text(weight: "bold")[串行 B=1])
  for i in range(0, 4) {
    let x0 = 2.6 + i * 2.15
    let is_late = i >= 3
    rect(
      (x0, 3.62), (x0 + 2.05, 4.38), radius: 2.5pt,
      fill: if is_late { softbad } else { rgb("#F1F5F9") },
      stroke: 0.8pt + if is_late { bad } else { muted }
    )
    content((x0 + 1.02, 4.0), text(size: 7.3pt, fill: if is_late { bad } else { ink })[R#str(i + 1) (3.45ms)])
  }
  rect((11.6, 3.62), (13.65, 4.38), radius: 2.5pt, fill: rgb("#F1F5F9"), stroke: 0.8pt + muted)
  content((12.62, 4.0), text(size: 7.3pt)[R5 (3.45ms)])

  // Row 2: Fixed Batch B=16
  content((2.1, 2.55), anchor: "east", text(weight: "bold")[固定批 B=16])
  rect((2.6, 2.17), (9.9, 2.93), radius: 2.5pt, fill: softbad, stroke: 0.8pt + bad)
  content((6.25, 2.55), text(size: 7.4pt, fill: bad)[仅到 4 请求，苦等后续 12 请求超时])
  rect((11.3, 2.17), (16.8, 2.93), radius: 2.5pt, fill: softbad, stroke: 0.8pt + bad)
  content((14.05, 2.55), text(size: 7.4pt, fill: bad)[低谷期攒批停滞 (P99 = 448 ms)])

  // Row 3: Dynamic Batching (Bmax=16, W=3ms)
  content((2.1, 1.1), anchor: "east", text(weight: "bold", fill: accent)[动态批 W=3ms])
  rect((2.6, 0.72), (4.4, 1.48), radius: 2.5pt, fill: rgb("#FEF3C7"), stroke: 0.7pt + rgb("#D97706"))
  content((3.5, 1.1), text(size: 7.2pt)[窗 3ms])
  rect((4.4, 0.72), (7.0, 1.48), radius: 2.5pt, fill: soft, stroke: 0.9pt + accent)
  content((5.7, 1.1), text(size: 7.4pt, weight: "bold", fill: accent)[合批 B=4 (4.2ms)])

  rect((11.3, 0.72), (13.1, 1.48), radius: 2.5pt, fill: rgb("#FEF3C7"), stroke: 0.7pt + rgb("#D97706"))
  content((12.2, 1.1), text(size: 7.2pt)[超时发车])
  rect((13.1, 0.72), (15.2, 1.48), radius: 2.5pt, fill: soft, stroke: 0.9pt + accent)
  content((14.15, 1.1), text(size: 7.4pt, weight: "bold", fill: accent)[B=1 (3.45ms)])

  // Bottom time axis
  line((2.4, 0.2), (16.9, 0.2), stroke: 0.8pt + ink, mark: (end: ">"))
  content((16.9, -0.14), anchor: "east", text(size: 7.3pt, fill: muted)[时间推进方向 (全部请求均在 25 ms SLO 内返回)])
})
