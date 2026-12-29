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

  let x0 = 1.80
  let u = 0.47
  let row_y = (3.75, 2.90, 2.05, 1.20)
  let bh = 0.58

  rect((x0, 4.30), (x0 + 3 * u, 4.66), fill: rgb("#F1F5F9"), stroke: 0.6pt + muted, radius: 1.5pt)
  content((x0 + 1.5 * u, 4.48), text(size: 7.1pt)[预热])

  rect((x0 + 3 * u, 4.30), (x0 + 18 * u, 4.66), fill: rgb("#ECFEFF"), stroke: 0.6pt + accent, radius: 1.5pt)
  content((x0 + 10.5 * u, 4.48), text(size: 7.3pt, fill: accent)[稳态 1F1B 期（每完成 1 拍 B 即释放 1 份旧激活）])

  rect((x0 + 18 * u, 4.30), (x0 + 27 * u, 4.66), fill: rgb("#EFF6FF"), stroke: 0.6pt + bwd_stroke, radius: 1.5pt)
  content((x0 + 22.5 * u, 4.48), text(size: 7.3pt, fill: bwd_stroke)[排空期])

  // 精确预计算 1F1B (p=4, m=6, t_f=1, t_b=2) 各阶段块坐标
  // S3: F0[3,4) B0[4,6) F1[6,7) B1[7,9) F2[9,10) B2[10,12) F3[12,13) B3[13,15) F4[15,16) B4[16,18) F5[18,19) B5[19,21)
  // S2: F0[2,3) F1[3,4) B0[6,8) F2[8,9) B1[9,11) F3[11,12) B2[12,14) F4[14,15) B3[15,17) F5[17,18) B4[18,20) B5[21,23)
  // S1: F0[1,2) F1[2,3) F2[3,4) B0[8,10) F3[10,11) B1[11,13) F4[13,14) B2[14,16) F5[16,17) B3[17,19) B4[20,22) B5[23,25)
  // S0: F0[0,1) F1[1,2) F2[2,3) F3[3,4) B0[10,12) F4[12,13) B1[13,15) F5[15,16) B2[16,18) B3[19,21) B4[22,24) B5[25,27)
  let f_starts = (
    (0, 1, 2, 3, 12, 15),
    (1, 2, 3, 10, 13, 16),
    (2, 3, 8, 11, 14, 17),
    (3, 6, 9, 12, 15, 18),
  )
  let b_starts = (
    (10, 13, 16, 19, 22, 25),
    (8, 11, 14, 17, 20, 23),
    (6, 9, 12, 15, 18, 21),
    (4, 7, 10, 13, 16, 19),
  )

  for s in range(4) {
    let yc = row_y.at(s)
    content((1.68, yc), anchor: "east", text(weight: "medium")[阶段 #s])
    rect(
      (x0, yc - bh / 2),
      (x0 + 27 * u, yc + bh / 2),
      fill: bub_fill,
      stroke: (paint: bub_stroke, thickness: 0.55pt, dash: "dashed"),
      radius: 2pt,
    )
    let fs = f_starts.at(s)
    let bs = b_starts.at(s)
    for mb in range(6) {
      let fx = x0 + fs.at(mb) * u
      rect((fx, yc - bh / 2), (fx + u, yc + bh / 2), fill: accent_lt, stroke: 0.75pt + accent, radius: 1.2pt)
      content((fx + 0.5 * u, yc), text(size: 6.7pt, fill: accent, weight: "bold")[F#mb])

      let bx = x0 + bs.at(mb) * u
      rect((bx, yc - bh / 2), (bx + 2 * u, yc + bh / 2), fill: bwd_fill, stroke: 0.75pt + bwd_stroke, radius: 1.2pt)
      content((bx + u, yc), text(size: 7.0pt, fill: bwd_stroke, weight: "bold")[B#mb])
    }
  }

  // 时间轴
  line((x0, 0.58), (x0 + 27 * u, 0.58), stroke: 0.7pt + muted)
  for t in (0, 3, 6, 10, 12, 18, 21, 27) {
    let xt = x0 + t * u
    line((xt, 0.51), (xt, 0.65), stroke: 0.7pt + muted)
    content((xt, 0.30), text(size: 7.2pt, fill: muted)[#t])
  }
  content((x0 + 13.5 * u, -0.10), text(size: 8pt)[完工拍数与 GPipe 同为 $(m+p-1)(t_f+t_b)=27$ 拍，阶段 $s$ 预热 $p-1-s$ 次前向后即交替释放激活])
})
