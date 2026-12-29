#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FDECEC")
#let slate = rgb("#E2E8F0")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((1.3, 4.42), anchor: "west", text(fill: bad, size: 7.9pt)[请求级静态批处理：短序列陪等最长序列，填充空转且阻塞新请求])

  for (slot, y, act_w, lbl) in (
    ("槽 1", 3.80, 3.2, "R1 生成 (短)"),
    ("槽 2", 3.30, 9.2, "R2 生成 (最长请求决定整批释放)"),
    ("槽 3", 2.80, 4.6, "R3 生成 (中)"),
  ) {
    content((1.55, y + 0.19), text(size: 7.2pt)[#slot])
    rect((2.25, y), (2.25 + act_w, y + 0.38), fill: slate, stroke: 0.7pt + ink)
    content((2.25 + act_w / 2, y + 0.19), text(size: 7.0pt)[#lbl])
    if act_w < 9.2 {
      rect((2.25 + act_w, y), (11.45, y + 0.38), fill: softbad, stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"))
      content((2.25 + act_w + (9.2 - act_w) / 2, y + 0.19), text(size: 6.9pt, fill: bad)[EOS 后无效填充空转])
    }
  }
  rect((11.65, 2.80), (15.8, 4.18), fill: soft, stroke: 0.8pt + muted)
  content((13.72, 3.49), text(size: 7.2pt)[下一批 R4, R5, R6\ 被迫等到整批结束])

  line((1.2, 2.52), (15.8, 2.52), stroke: 0.5pt + slate)

  content((1.3, 2.22), anchor: "west", text(fill: accent, size: 7.9pt)[迭代级连续批处理：每步检查终止符，完结即释放槽位并补入新请求])

  content((1.55, 1.75), text(size: 7.2pt)[槽 1])
  rect((2.25, 1.56), (5.5, 1.94), fill: soft, stroke: 0.8pt + accent)
  content((3.87, 1.75), text(size: 7.0pt)[R1 完结即退])
  rect((5.55, 1.56), (10.35, 1.94), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((7.95, 1.75), text(size: 7.0pt)[R4 立即补位])
  rect((10.40, 1.56), (15.8, 1.94), fill: soft, stroke: 0.8pt + accent)
  content((13.10, 1.75), text(size: 7.0pt)[R6 接续执行])

  content((1.55, 1.25), text(size: 7.2pt)[槽 2])
  rect((2.25, 1.06), (11.45, 1.44), fill: soft, stroke: 0.8pt + accent)
  content((6.85, 1.25), text(size: 7.0pt)[R2 持续解码])
  rect((11.50, 1.06), (15.8, 1.44), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((13.65, 1.25), text(size: 7.0pt)[R7 立即补位])

  content((1.55, 0.75), text(size: 7.2pt)[槽 3])
  rect((2.25, 0.56), (6.9, 0.94), fill: soft, stroke: 0.8pt + accent)
  content((4.57, 0.75), text(size: 7.0pt)[R3 完结即退])
  rect((6.95, 0.56), (15.8, 0.94), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((11.37, 0.75), text(size: 7.0pt)[R5 立即补位])

  line((2.25, 0.30), (15.8, 0.30), mark: (end: ">"), stroke: 0.7pt + ink)
  content((9.0, 0.05), text(size: 7.0pt, fill: muted)[前向迭代时间轴 (零填充空转)])
})
