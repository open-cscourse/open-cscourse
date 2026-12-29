#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_lt = rgb("#E3FAFC")
#let bwd_fill = rgb("#D0EBFF")
#let bwd_stroke = rgb("#1864AB")
#let w_fill = rgb("#D3F9D8")
#let w_stroke = rgb("#2B8A3E")
#let bub_fill = rgb("#FFF5F5")
#let bub_stroke = rgb("#FFA8A8")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let x0 = 1.75
  let u = 0.71
  let bh = 0.39

  // 顶部图例
  rect((x0, 4.92), (x0 + 0.52, 5.20), fill: accent_lt, stroke: 0.75pt + accent, radius: 1.5pt)
  content((x0 + 0.64, 5.06), anchor: "west", text(size: 7.4pt)[前向 $F$ (1 拍)])

  rect((x0 + 3.1, 4.92), (x0 + 3.62, 5.20), fill: bwd_fill, stroke: 0.75pt + bwd_stroke, radius: 1.5pt)
  content((x0 + 3.74, 5.06), anchor: "west", text(size: 7.4pt)[激活梯度 $B$ (1 拍，跨卡依赖)])

  rect((x0 + 8.1, 4.92), (x0 + 8.62, 5.20), fill: w_fill, stroke: 0.75pt + w_stroke, radius: 1.5pt)
  content((x0 + 8.74, 5.06), anchor: "west", text(size: 7.4pt)[权重梯度 $W$ (1 拍，自由填隙)])

  // --- 上半：常规 1F1B (21 拍) ---
  content((x0, 4.58), anchor: "west", text(size: 7.8pt, weight: "bold", fill: bad)[常规 1F1B（合并 $B+W=2$ 拍）：总计 21 拍，每卡空转 9 拍（气泡率 $42.9%$）])
  let top_y = (4.16, 3.68, 3.20, 2.72)
  let f1_st = ((0, 1, 2, 3), (1, 2, 3, 10), (2, 3, 8, 11), (3, 6, 9, 12))
  let b1_st = ((10, 13, 16, 19), (8, 11, 14, 17), (6, 9, 12, 15), (4, 7, 10, 13))

  for s in range(4) {
    let yc = top_y.at(s)
    content((1.58, yc), anchor: "east", text(size: 7.3pt)[阶段 #s])
    rect((x0, yc - bh / 2), (x0 + 21 * u, yc + bh / 2), fill: bub_fill, stroke: (paint: bub_stroke, thickness: 0.5pt, dash: "dashed"), radius: 1.5pt)
    for mb in range(4) {
      let fx = x0 + f1_st.at(s).at(mb) * u
      rect((fx, yc - bh / 2), (fx + u, yc + bh / 2), fill: accent_lt, stroke: 0.7pt + accent)
      content((fx + 0.5 * u, yc), text(size: 6.3pt, fill: accent)[F#mb])

      let bx = x0 + b1_st.at(s).at(mb) * u
      rect((bx, yc - bh / 2), (bx + 2 * u, yc + bh / 2), fill: bwd_fill, stroke: 0.7pt + bwd_stroke)
      content((bx + u, yc), text(size: 6.3pt, fill: bwd_stroke)[B#mb+W#mb])
    }
  }

  // --- 下半：零气泡 ZB-H1 (15 拍) ---
  content((x0, 2.16), anchor: "west", text(size: 7.8pt, weight: "bold", fill: w_stroke)[零气泡 ZB-H1（$B$ 单拍急传、$W$ 延后填隙）：总计 15 拍，每卡空转仅 3 拍（气泡率 $20.0%$）])
  let bot_y = (1.74, 1.26, 0.78, 0.30)
  let zf = ((0, 1, 2, 3), (1, 2, 3, 7), (2, 3, 6, 8), (3, 5, 7, 9))
  let zb = ((7, 9, 11, 13), (6, 8, 10, 12), (5, 7, 9, 11), (4, 6, 8, 10))
  let zw = ((8, 10, 12, 14), (9, 11, 13, 14), (10, 12, 13, 14), (11, 12, 13, 14))

  for s in range(4) {
    let yc = bot_y.at(s)
    content((1.58, yc), anchor: "east", text(size: 7.3pt)[阶段 #s])
    rect((x0, yc - bh / 2), (x0 + 15 * u, yc + bh / 2), fill: bub_fill, stroke: (paint: bub_stroke, thickness: 0.5pt, dash: "dashed"), radius: 1.5pt)
    for mb in range(4) {
      let fx = x0 + zf.at(s).at(mb) * u
      rect((fx, yc - bh / 2), (fx + u, yc + bh / 2), fill: accent_lt, stroke: 0.7pt + accent)
      content((fx + 0.5 * u, yc), text(size: 6.3pt, fill: accent)[F#mb])

      let bx = x0 + zb.at(s).at(mb) * u
      rect((bx, yc - bh / 2), (bx + u, yc + bh / 2), fill: bwd_fill, stroke: 0.7pt + bwd_stroke)
      content((bx + 0.5 * u, yc), text(size: 6.3pt, fill: bwd_stroke)[B#mb])

      let wx = x0 + zw.at(s).at(mb) * u
      rect((wx, yc - bh / 2), (wx + u, yc + bh / 2), fill: w_fill, stroke: 0.7pt + w_stroke)
      content((wx + 0.5 * u, yc), text(size: 6.3pt, fill: w_stroke)[W#mb])
    }
  }

  let x15 = x0 + 15 * u
  let x21 = x0 + 21 * u
  line((x15, 0.05), (x15, 2.00), stroke: (paint: w_stroke, thickness: 0.9pt, dash: "dashed"))
  line((x15 + 0.12, 1.02), (x21 - 0.12, 1.02), stroke: 0.85pt + w_stroke, mark: (start: ">", end: ">", fill: w_stroke, scale: 0.4))
  content(((x15 + x21) / 2, 1.34), text(size: 7.4pt, fill: w_stroke, weight: "bold")[直接缩短 6 拍])
  content(((x15 + x21) / 2, 0.68), text(size: 7.0pt, fill: muted)[峰值激活仍 $<= 4$])
})
