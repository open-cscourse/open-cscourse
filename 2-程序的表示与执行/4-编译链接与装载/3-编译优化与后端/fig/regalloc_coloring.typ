#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FCEAEA")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((3.8, 6.2), text(weight: "bold")[虚拟寄存器活跃区间（物理上限 k = 3）])

  for (idx, lbl) in ((0, "I0"), (1, "I1"), (2, "I2"), (3, "I3"), (4, "I4")) {
    let y = 5.2 - idx * 1.0
    line((1.2, y), (7.2, y), stroke: (paint: rgb("#DCE3E8"), thickness: 0.6pt))
    content((0.6, y), text(size: 8pt, fill: muted)[#lbl])
  }

  let bar(x, y1, y2, name, wt, col, fillcol) = {
    rect((x - 0.32, y2), (x + 0.32, y1), radius: 2pt, stroke: 0.9pt + col, fill: fillcol)
    content((x, 5.65), text(size: 7.8pt, weight: "bold", fill: col)[#name])
    content((x, 0.55), text(size: 7.2pt, fill: muted)[权重 #wt])
  }

  bar(2.1, 5.2, 1.2, "v_cold", "1", bad, softbad)
  bar(3.5, 4.2, 1.2, "v0", "10", accent, soft)
  bar(4.9, 3.2, 1.2, "v1", "10", ink, rgb("#EEF2F5"))
  bar(6.3, 2.2, 1.2, "v2", "10", rgb("#2B6CB0"), rgb("#EBF4FF"))

  rect((1.5, 1.1), (6.9, 2.3), radius: 3pt, stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((4.2, 0.05), text(size: 7.8pt, fill: bad)[I3 至 I4 处 4 个变量同时活跃，超出 3 个物理寄存器])

  content((12.2, 6.2), text(weight: "bold")[冲突图着色与低权重变量溢出])

  let p_cold = (10.0, 4.5)
  let p_v0 = (14.4, 4.5)
  let p_v1 = (10.0, 1.7)
  let p_v2 = (14.4, 1.7)

  for a in (p_cold, p_v0, p_v1, p_v2) {
    for b in (p_cold, p_v0, p_v1, p_v2) {
      if a != b {
        line(a, b, stroke: 0.7pt + muted)
      }
    }
  }

  circle(p_cold, radius: 0.84, fill: softbad, stroke: 1.1pt + bad)
  content(p_cold, align(center, text(size: 7.6pt, weight: "bold", fill: bad)[`v_cold`\ 溢出至栈]))

  circle(p_v0, radius: 0.84, fill: soft, stroke: 1.0pt + accent)
  content(p_v0, align(center, text(size: 7.6pt, weight: "bold", fill: accent)[`v0`\ 分得 `r2`]))

  circle(p_v1, radius: 0.84, fill: rgb("#EEF2F5"), stroke: 1.0pt + ink)
  content(p_v1, align(center, text(size: 7.6pt, weight: "bold")[`v1`\ 分得 `r1`]))

  circle(p_v2, radius: 0.84, fill: rgb("#EBF4FF"), stroke: 1.0pt + rgb("#2B6CB0"))
  content(p_v2, align(center, text(size: 7.6pt, weight: "bold", fill: rgb("#2B6CB0"))[`v2`\ 分得 `r0`]))

  content((12.2, 0.05), text(size: 7.8pt, fill: ink)[按 `权重/度数` 最小挑出 `v_cold` 插入栈帧读写])
})
