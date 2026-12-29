#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_lt = rgb("#E3FAFC")
#let accent_md = rgb("#99E9F2")
#let bwd_fill = rgb("#D0EBFF")
#let bwd_stroke = rgb("#1864AB")
#let w_fill = rgb("#E6FCF5")
#let w_stroke = rgb("#087F5B")
#let bub_fill = rgb("#FFF5F5")
#let bub_stroke = rgb("#FFA8A8")
#let muted = rgb("#64748B")
#let panel_bg = rgb("#F8FAFC")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let x0 = 2.0
  let u = 1.12
  let row_y = (3.40, 2.65, 1.90, 1.15)
  let bh = 0.54

  // 顶部图例
  rect((x0, 3.98), (x0 + 0.65, 4.30), fill: accent_lt, stroke: 0.8pt + accent, radius: 2pt)
  content((x0 + 0.80, 4.14), anchor: "west", text(size: 7.8pt)[前向 F (1 拍)])

  rect((x0 + 3.4, 3.98), (x0 + 4.25, 4.30), fill: bwd_fill, stroke: 0.8pt + bwd_stroke, radius: 2pt)
  content((x0 + 4.40, 4.14), anchor: "west", text(size: 7.8pt)[反向 B (2 拍)])

  rect((x0 + 7.2, 3.98), (x0 + 7.95, 4.30), fill: bub_fill, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"), radius: 2pt)
  content((x0 + 8.10, 4.14), anchor: "west", text(size: 7.8pt, fill: bad)[串行空转气泡])

  for s in range(4) {
    let yc = row_y.at(s)
    content((1.85, yc), anchor: "east", text(weight: "medium")[阶段 #s])
    // 整行底框（气泡背景）
    rect(
      (x0, yc - bh / 2),
      (x0 + 12 * u, yc + bh / 2),
      fill: bub_fill,
      stroke: (paint: bub_stroke, thickness: 0.6pt, dash: "dashed"),
      radius: 2pt,
    )
    // 拍刻度虚线
    for t in range(1, 12) {
      line((x0 + t * u, yc - bh / 2), (x0 + t * u, yc + bh / 2), stroke: (paint: rgb("#F1F5F9"), thickness: 0.5pt))
    }
    // 前向块 F0: [s, s+1)
    let fx1 = x0 + s * u
    let fx2 = x0 + (s + 1) * u
    rect((fx1, yc - bh / 2), (fx2, yc + bh / 2), fill: accent_lt, stroke: 0.9pt + accent, radius: 2pt)
    content(((fx1 + fx2) / 2, yc), text(size: 8pt, fill: accent, weight: "bold")[F])

    // 反向块 B0: [4 + (3-s)*2, 6 + (3-s)*2)
    let bt1 = 4 + (3 - s) * 2
    let bt2 = bt1 + 2
    let bx1 = x0 + bt1 * u
    let bx2 = x0 + bt2 * u
    rect((bx1, yc - bh / 2), (bx2, yc + bh / 2), fill: bwd_fill, stroke: 0.9pt + bwd_stroke, radius: 2pt)
    content(((bx1 + bx2) / 2, yc), text(size: 8pt, fill: bwd_stroke, weight: "bold")[B])
  }

  // 跨阶段点对点接力箭头
  for s in range(3) {
    let y_top = row_y.at(s) - bh / 2
    let y_bot = row_y.at(s + 1) + bh / 2
    let xf = x0 + (s + 1) * u
    line((xf, y_top), (xf, y_bot), stroke: 0.8pt + accent, mark: (end: ">", fill: accent, scale: 0.45))

    let tb = 6 + (2 - s) * 2
    let xb = x0 + tb * u
    line((xb, y_bot), (xb, y_top), stroke: 0.8pt + bwd_stroke, mark: (end: ">", fill: bwd_stroke, scale: 0.45))
  }

  // 时间刻度轴
  line((x0, 0.55), (x0 + 12 * u, 0.55), stroke: 0.7pt + muted, mark: (end: ">", fill: muted, scale: 0.45))
  for t in range(13) {
    let xt = x0 + t * u
    line((xt, 0.50), (xt, 0.60), stroke: 0.6pt + muted)
    content((xt, 0.28), text(size: 7.5pt, fill: muted)[#t])
  }
  content((x0 + 6 * u, -0.18), text(size: 8pt, fill: ink)[单步总拍数 12 拍：任一时刻仅 1 卡计算、3 卡空等，气泡率 $(p-1)/p = 3/4 = 75.0%$])
})
