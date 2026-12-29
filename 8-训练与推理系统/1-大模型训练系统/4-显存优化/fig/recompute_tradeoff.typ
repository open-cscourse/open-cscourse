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

  content((3.5, 5.55), text(size: 8.1pt)[单层前向中间激活去留策略])

  let boxes = (
    (0.2, 4.35, 6.8, 5.10, soft-accent, 0.8pt + accent, [层输入边界张量 (2sbh)  均保留]),
    (0.2, 3.35, 6.8, 4.10, soft-ink, 0.7pt + ink, [QKV 与前馈矩阵乘输出 (32sbh)  选择性保留]),
    (0.2, 2.05, 6.8, 3.12, soft-bad, (paint: bad, thickness: 0.9pt, dash: "dashed"), [注意力分数与概率掩码 (5as²b)\ 占显存高比重，重算仅 4bs²h，优先丢弃]),
  )
  for (x1, y1, x2, y2, bg, st, lbl) in boxes {
    rect((x1, y1), (x2, y2), radius: 3pt, fill: bg, stroke: st)
    content(((x1 + x2) / 2, (y1 + y2) / 2), align(center, text(size: 7.1pt)[#lbl]))
  }
  content((3.5, 1.40), align(center, text(size: 7.0pt, fill: muted)[7B 模型 s=4096, b=1 单步激活与额外算力账本]))

  content((11.2, 5.55), text(size: 8.1pt)[激活显存峰值与额外算力代价])

  content((7.3, 4.72), anchor: "west", text(size: 7.4pt)[不重计算])
  rect((9.4, 4.52), (14.4, 4.92), fill: soft-bad, stroke: 0.7pt + bad)
  content((11.9, 4.72), text(size: 7.1pt, fill: bad)[104.2 GB  (算力 +0%)])

  content((7.3, 3.55), anchor: "west", text(size: 7.4pt)[选择性重计算])
  rect((9.4, 3.35), (10.28, 3.75), fill: soft-accent, stroke: 0.8pt + accent)
  content((10.42, 3.55), anchor: "west", text(size: 7.1pt, fill: accent)[18.3 GB (-82.5%, 算力 +4.8%)])

  content((7.3, 2.38), anchor: "west", text(size: 7.4pt)[全层检查点])
  rect((9.4, 2.18), (9.54, 2.58), fill: accent, stroke: 0.8pt + accent)
  content((9.70, 2.38), anchor: "west", text(size: 7.1pt, fill: ink)[1.6 GB (-98.4%, 算力 +33.3%)])

  line((9.4, 1.75), (14.5, 1.75), stroke: 0.6pt + muted)
  content((9.4, 1.40), text(size: 6.8pt, fill: muted)[0 GB])
  content((14.3, 1.40), text(size: 6.8pt, fill: muted)[104 GB])
})
