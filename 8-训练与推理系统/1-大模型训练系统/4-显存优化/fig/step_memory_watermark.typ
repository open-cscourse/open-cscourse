#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FCEAEA")
#let soft-ink = rgb("#EEF2F5")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let x0 = 1.8
  let y0 = 0.68
  let xmax = 16.2
  let ymax = 4.45

  rect((x0, y0), (15.7, y0 + 0.32), fill: soft-ink, stroke: 0.6pt + ink)
  content((4.6, y0 + 0.16), text(size: 6.9pt)[半精度参数 14 GB])

  line(
    (5.4, y0 + 0.32),
    (9.4, y0 + 0.32),
    (9.4, y0 + 0.64),
    close: true,
    fill: rgb("#D8E6EC"),
    stroke: 0.6pt + accent,
  )
  content((8.55, y0 + 0.44), text(size: 6.4pt, fill: accent)[梯度 +14G])

  rect((9.4, y0 + 0.32), (15.7, y0 + 1.78), fill: rgb("#DCEEF2"), stroke: 0.7pt + accent)
  content((12.55, y0 + 0.98), align(center, text(size: 7.1pt, fill: ink)[首次更新分配主权重与矩状态\ 常驻基线跃升至 112 GB]))

  line(
    (x0, y0 + 0.32),
    (5.4, y0 + 1.90),
    (9.4, y0 + 0.64),
    (5.4, y0 + 0.32),
    close: true,
    fill: soft-accent,
    stroke: 1.0pt + accent,
  )
  content((5.35, y0 + 0.88), align(center, text(size: 7.0pt, fill: accent)[前向激活累积\ +104 GB]))

  line(
    (11.0, y0 + 1.78),
    (14.9, y0 + 3.42),
    (15.7, y0 + 2.98),
    (15.7, y0 + 1.78),
    close: true,
    fill: soft-bad,
    stroke: 1.0pt + bad,
  )
  content((13.9, y0 + 2.42), align(center, text(size: 7.1pt, fill: bad)[次步激活叠加\ 峰值 216 GB]))

  let y80 = y0 + 1.28
  line((x0, y80), (15.9, y80), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((9.25, y80 + 0.23), anchor: "east", text(size: 6.9pt, fill: bad)[单卡 HBM 上限 80 GB])

  line((x0, y0), (xmax, y0), mark: (end: ">", size: 0.14), stroke: 0.8pt + ink)
  line((x0, y0), (x0, ymax), mark: (end: ">", size: 0.14), stroke: 0.8pt + ink)
  content((x0 - 0.15, ymax - 0.08), anchor: "east", text(size: 7.3pt)[显存])

  for (val, yh) in (("0", 0.0), ("80G", 1.28), ("112G", 1.78), ("216G", 3.42)) {
    line((x0 - 0.12, y0 + yh), (x0, y0 + yh), stroke: 0.6pt + ink)
    content((x0 - 0.2, y0 + yh), anchor: "east", text(size: 6.8pt, fill: muted)[#val])
  }

  line((5.4, y0), (5.4, y0 + 1.98), stroke: (paint: muted, thickness: 0.5pt, dash: "dotted"))
  line((9.4, y0), (9.4, y0 + 1.98), stroke: (paint: muted, thickness: 0.5pt, dash: "dotted"))
  line((11.0, y0), (11.0, y0 + 1.98), stroke: (paint: muted, thickness: 0.5pt, dash: "dotted"))

  content((3.6, y0 - 0.26), text(size: 7.1pt)[第 1 步前向])
  content((7.4, y0 - 0.26), text(size: 7.1pt)[第 1 步反向释放])
  content((10.2, y0 - 0.26), text(size: 7.1pt)[更新步])
  content((13.5, y0 - 0.26), text(size: 7.1pt)[第 2 步前向溢出])
})
