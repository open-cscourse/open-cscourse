#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_lt = rgb("#E3FAFC")
#let chunk2_lt = rgb("#E6FCF5")
#let chunk2_st = rgb("#087F5B")
#let bub_fill = rgb("#FFF5F5")
#let muted = rgb("#64748B")
#let panel_bg = rgb("#F8FAFC")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((7.4, 5.45), text(weight: "bold", size: 8.4pt)[物理设备映射 $v=2$ 个不相邻虚拟阶段（环形穿越两圈）])

  for s in range(4) {
    let gx = 0.50 + s * 3.55
    rect((gx, 3.25), (gx + 3.00, 5.12), fill: panel_bg, stroke: 0.75pt + rgb("#94A3B8"), radius: 3pt)
    content((gx + 1.50, 4.86), text(weight: "bold", size: 7.8pt)[物理设备 #s])

    rect((gx + 0.18, 4.14), (gx + 2.82, 4.62), fill: accent_lt, stroke: 0.85pt + accent, radius: 2pt)
    content((gx + 1.50, 4.38), text(size: 7.4pt, fill: accent, weight: "medium")[虚拟阶段 #s])

    let vs2 = s + 4
    rect((gx + 0.18, 3.44), (gx + 2.82, 3.92), fill: chunk2_lt, stroke: 0.85pt + chunk2_st, radius: 2pt)
    content((gx + 1.50, 3.68), text(size: 7.4pt, fill: chunk2_st, weight: "medium")[虚拟阶段 #vs2])
  }

  for s in range(3) {
    let x1 = 0.50 + s * 3.55 + 2.82
    let x2 = 0.50 + (s + 1) * 3.55 + 0.18
    line((x1, 4.38), (x2, 4.38), stroke: 0.9pt + accent, mark: (end: ">", fill: accent, scale: 0.42))
    line((x1, 3.68), (x2, 3.68), stroke: 0.9pt + chunk2_st, mark: (end: ">", fill: chunk2_st, scale: 0.42))
  }

  line(
    (13.97, 4.38),
    (14.42, 4.38),
    (14.42, 2.94),
    (0.24, 2.94),
    (0.24, 3.68),
    (0.68, 3.68),
    stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"),
    mark: (end: ">", fill: bad, scale: 0.42),
  )
  content((7.4, 2.66), text(size: 7.4pt, fill: bad)[环形回绕传输：单微批跨卡点对点消息增至 $2(p v - 1)$ 次])

  // 下半部：固定总计算量下 (p=4, m=4) 头尾填充气泡缩小 v=2 倍的定量对照
  content((2.15, 1.92), anchor: "east", text(size: 7.6pt, weight: "medium")[常规 1F1B ($v=1$)])
  let bx0 = 2.30
  let w1 = 1.25
  rect((bx0, 1.64), (bx0 + 3 * w1, 2.18), fill: bub_fill, stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), radius: 2pt)
  content((bx0 + 1.5 * w1, 1.91), text(size: 7.3pt, fill: bad)[头尾气泡 $3(t_f+t_b)$])
  rect((bx0 + 3 * w1, 1.64), (bx0 + 7 * w1, 2.18), fill: accent_lt, stroke: 0.85pt + accent, radius: 2pt)
  content((bx0 + 5 * w1, 1.91), text(size: 7.4pt, fill: accent)[有效计算 $4(t_f+t_b)$])
  content((bx0 + 7 * w1 + 0.20, 1.91), anchor: "west", text(size: 7.5pt)[气泡率 $3/7 approx 42.9%$])

  content((2.15, 1.02), anchor: "east", text(size: 7.6pt, weight: "medium")[交错 1F1B ($v=2$)])
  rect((bx0, 0.74), (bx0 + 1.5 * w1, 1.28), fill: bub_fill, stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), radius: 2pt)
  content((bx0 + 0.75 * w1, 1.01), text(size: 7.1pt, fill: bad)[气泡减半])
  rect((bx0 + 1.5 * w1, 0.74), (bx0 + 5.5 * w1, 1.28), fill: chunk2_lt, stroke: 0.85pt + chunk2_st, radius: 2pt)
  content((bx0 + 3.5 * w1, 1.01), text(size: 7.4pt, fill: chunk2_st)[相同有效计算 $4(t_f+t_b)$])
  content((bx0 + 5.5 * w1 + 0.20, 1.01), anchor: "west", text(size: 7.5pt, fill: chunk2_st, weight: "medium")[气泡率 $(p-1)/(v m + p - 1) = 3/11 approx 27.3%$])
})
