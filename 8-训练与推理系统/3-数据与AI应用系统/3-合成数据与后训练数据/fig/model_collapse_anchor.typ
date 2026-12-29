#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Top panel: unverified recursive collapse
  content((0.0, 9.15), anchor: "west", text(weight: "bold", fill: org_s)[无验证闭环递归重训练：罕见长尾逐代灭绝])

  // Card 1: Gen 0 (width 4.8, height 3.5)
  rect((0.0, 5.25), (4.8, 8.75), radius: 0.14, fill: gry_f, stroke: 0.9pt + gry_s)
  content((2.4, 8.30), text(size: 8pt, weight: "bold")[第 0 代真实分布])
  line((0.5, 6.25), (4.3, 6.25), stroke: 0.7pt + gry_s)
  let h0 = (0.35, 0.55, 1.10, 1.55, 1.20, 1.35, 0.50, 0.32)
  for (i, hv) in h0.enumerate() {
    let xc = 0.82 + i * 0.45
    let col = if i <= 1 or i >= 6 { blue_s } else { gry_s }
    rect((xc - 0.13, 6.25), (xc + 0.13, 6.25 + hv), fill: col, stroke: none)
  }
  content((2.4, 5.72), text(size: 7.5pt)[长尾完备，熵 1.69])

  // Arrow 0 -> 2
  line((4.95, 7.0), (6.45, 7.0), stroke: 1.0pt + org_s, mark: arr(org_s))
  content((5.70, 7.50), text(size: 7.4pt, fill: org_s)[低温抽样])

  // Card 2: Gen 2 (width 4.8, height 3.5)
  rect((6.6, 5.25), (11.4, 8.75), radius: 0.14, fill: org_f, stroke: 0.9pt + org_s)
  content((9.0, 8.30), text(size: 8pt, weight: "bold")[第 2 代合成分布])
  line((7.1, 6.25), (10.9, 6.25), stroke: 0.7pt + gry_s)
  let h2 = (0.0, 0.18, 1.25, 1.72, 1.05, 0.92, 0.12, 0.0)
  for (i, hv) in h2.enumerate() {
    let xc = 7.42 + i * 0.45
    if hv > 0.01 {
      rect((xc - 0.13, 6.25), (xc + 0.13, 6.25 + hv), fill: org_s, stroke: none)
    }
  }
  content((9.0, 5.72), text(size: 7.5pt)[外侧长尾漏采归零])

  // Arrow 2 -> 10
  line((11.55, 7.0), (13.05, 7.0), stroke: 1.0pt + org_s, mark: arr(org_s))
  content((12.30, 7.50), text(size: 7.4pt, fill: org_s)[误差累积])

  // Card 3: Gen 10 (width 4.8, height 3.5)
  rect((13.2, 5.25), (18.0, 8.75), radius: 0.14, fill: org_f, stroke: 1.1pt + org_s)
  content((15.6, 8.30), text(size: 8pt, weight: "bold", fill: org_s)[第 10 代坍塌分布])
  line((13.7, 6.25), (17.5, 6.25), stroke: 0.7pt + gry_s)
  let h10 = (0.0, 0.0, 0.22, 1.85, 0.14, 0.0, 0.0, 0.0)
  for (i, hv) in h10.enumerate() {
    let xc = 14.02 + i * 0.45
    if hv > 0.01 {
      rect((xc - 0.13, 6.25), (xc + 0.13, 6.25 + hv), fill: org_s, stroke: none)
    }
  }
  content((15.6, 5.72), text(size: 7.5pt, fill: org_s)[单一尖峰，熵 0.03])

  // Bottom panel: verified synthesis + human anchor mixing
  content((0.0, 4.35), anchor: "west", text(weight: "bold", fill: grn_s)[外部验证筛选加真实人类锚点混配：守住长尾分布])

  cbox(draw, (0.0, 2.10), (5.2, 3.80), blue_s, blue_f, [
    *多路采样与外部验证*\
    #text(size: 7.5pt)[优先保留正确长尾轨迹]
  ])

  cbox(draw, (0.0, 0.0), (5.2, 1.65), gry_s, gry_f, [
    *真实人类锚点语料*\
    #text(size: 7.5pt)[固定配比 $alpha = 0.25$]
  ])

  line((5.2, 2.95), (6.9, 2.30), stroke: 1.0pt + blue_s, mark: arr(blue_s))
  line((5.2, 0.82), (6.9, 1.55), stroke: 1.0pt + gry_s, mark: arr(gry_s))

  cbox(draw, (7.0, 0.90), (11.8, 2.95), blue_s, blue_f, [
    *加权分布混配*\
    #text(size: 7.5pt)[$(1 - alpha) hat(P)_"synth" + alpha P_"true"$]
  ])

  line((11.8, 1.92), (13.1, 1.92), stroke: 1.0pt + grn_s, mark: arr(grn_s))

  cbox(draw, (13.2, 0.90), (18.0, 2.95), grn_s, grn_f, [
    *第 10 代稳健分布*\
    #text(size: 7.5pt)[长尾全存，熵稳在 1.70]
  ])
})
