#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_lt = rgb("#E3FAFC")
#let bwd_fill = rgb("#D0EBFF")
#let bwd_stroke = rgb("#1864AB")
#let bub_fill = rgb("#FFF5F5")
#let bub_stroke = rgb("#FFA8A8")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let x0 = 1.85
  let u = 0.70
  let row_y = (3.55, 2.80, 2.05, 1.30)
  let bh = 0.54

  // 顶部图例
  rect((x0, 4.35), (x0 + 0.6, 4.65), fill: accent_lt, stroke: 0.8pt + accent, radius: 1.5pt)
  content((x0 + 0.72, 4.50), anchor: "west", text(size: 7.8pt)[微批前向 $F_0..F_3$])

  rect((x0 + 3.9, 4.35), (x0 + 4.7, 4.65), fill: bwd_fill, stroke: 0.8pt + bwd_stroke, radius: 1.5pt)
  content((x0 + 4.82, 4.50), anchor: "west", text(size: 7.8pt)[微批反向 $B_0..B_3$])

  rect((x0 + 8.3, 4.35), (x0 + 9.0, 4.65), fill: bub_fill, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"), radius: 1.5pt)
  content((x0 + 9.12, 4.50), anchor: "west", text(size: 7.8pt, fill: bad)[头尾填充与排空气泡])

  for s in range(4) {
    let yc = row_y.at(s)
    content((1.65, yc), anchor: "east", text(weight: "medium")[阶段 #s])
    rect(
      (x0, yc - bh / 2),
      (x0 + 21 * u, yc + bh / 2),
      fill: bub_fill,
      stroke: (paint: bub_stroke, thickness: 0.55pt, dash: "dashed"),
      radius: 2pt,
    )
    for mb in range(4) {
      let fx1 = x0 + (s + mb) * u
      let fx2 = fx1 + u
      rect((fx1, yc - bh / 2), (fx2, yc + bh / 2), fill: accent_lt, stroke: 0.8pt + accent, radius: 1.5pt)
      content(((fx1 + fx2) / 2, yc), text(size: 7.2pt, fill: accent, weight: "bold")[F#mb])

      let bt1 = 7 + (3 - s) * 2 + mb * 2
      let bx1 = x0 + bt1 * u
      let bx2 = bx1 + 2 * u
      rect((bx1, yc - bh / 2), (bx2, yc + bh / 2), fill: bwd_fill, stroke: 0.8pt + bwd_stroke, radius: 1.5pt)
      content(((bx1 + bx2) / 2, yc), text(size: 7.5pt, fill: bwd_stroke, weight: "bold")[B#mb])
    }
  }

  // 全前向与全反向分界线 t = 7（在阶段 0 气泡文字处留空，避免穿过文字）
  let x_split = x0 + 7 * u
  line((x_split, 0.90), (x_split, 3.20), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  line((x_split, 3.88), (x_split, 4.14), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((x_split + 0.14, 4.04), anchor: "west", text(size: 7.5pt, fill: bad)[各阶段须缓存全部 $m=4$ 份激活至反向])

  // 阶段 0 中间等待标注 (9 拍气泡)，双段短箭头不穿透文字
  let x_b0_start = x0 + 4 * u
  let x_b0_end = x0 + 13 * u
  line((x_b0_start + 0.55, row_y.at(0)), (x_b0_start + 0.08, row_y.at(0)), stroke: 0.75pt + bad, mark: (end: ">", fill: bad, scale: 0.35))
  line((x_b0_end - 0.55, row_y.at(0)), (x_b0_end - 0.08, row_y.at(0)), stroke: 0.75pt + bad, mark: (end: ">", fill: bad, scale: 0.35))
  content((x0 + 8.5 * u, row_y.at(0)), text(size: 7.3pt, fill: bad)[气泡 $(p-1)(t_f+t_b)=9$ 拍])

  // 底部时间轴与气泡公式推导
  line((x0, 0.65), (x0 + 21 * u, 0.65), stroke: 0.7pt + muted)
  for t in (0, 3, 7, 13, 15, 21) {
    let xt = x0 + t * u
    line((xt, 0.58), (xt, 0.72), stroke: 0.7pt + muted)
    content((xt, 0.36), text(size: 7.4pt, fill: muted)[#t])
  }
  content((x0 + 10.5 * u, -0.06), text(size: 8pt)[总时长 $(m+p-1)(t_f+t_b)=21$ 拍，气泡率 $(p-1)/(m+p-1) = 3/7 approx 42.9%$])
})
