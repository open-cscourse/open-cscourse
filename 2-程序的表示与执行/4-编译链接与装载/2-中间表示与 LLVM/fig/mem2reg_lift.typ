#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let muted = rgb("#60707E")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 左框：前端直出栈槽形式 (-O0)
  rect((0, 0), (7.1, 6.6), radius: 4pt, stroke: 0.75pt + bad, fill: rgb("#FFFDFD"))
  content((3.55, 6.15), text(weight: "bold", fill: bad)[前端直出栈槽 IR (44 条静态指令)])

  rect((0.35, 4.35), (6.75, 5.65), radius: 3pt, stroke: 0.65pt + ink, fill: rgb("#F6F8F9"))
  content((0.55, 5.30), anchor: "west", text(size: 7.2pt, raw("entry: %acc = alloca i32, align 4")))
  content((0.55, 4.80), anchor: "west", text(size: 7.2pt, raw("       store i32 0, ptr %acc")))

  rect((0.35, 2.35), (6.75, 4.00), radius: 3pt, stroke: 0.65pt + bad, fill: rgb("#FFF3F3"))
  content((0.55, 3.65), anchor: "west", text(size: 7.2pt, raw("then:  %v0 = load i32, ptr %acc")))
  content((0.55, 3.15), anchor: "west", text(size: 7.2pt, raw("       %a0 = add i32 %v0, %v1")))
  content((0.55, 2.65), anchor: "west", text(size: 7.2pt, raw("       store i32 %a0, ptr %acc")))

  rect((0.35, 1.05), (6.75, 2.00), radius: 3pt, stroke: 0.65pt + ink, fill: rgb("#F6F8F9"))
  content((0.55, 1.52), anchor: "west", text(size: 7.2pt, raw("end:   %res = load i32, ptr %acc")))

  content((3.55, 0.45), text(size: 7.4pt, fill: bad)[n=10 执行 182 步，87 次访存，0 条 φ])

  // 中间转换箭头：mem2reg
  rect((7.4, 2.75), (9.1, 3.95), radius: 4pt, stroke: 0.9pt + accent, fill: soft)
  content((8.25, 3.52), text(weight: "bold", fill: accent, raw("mem2reg")))
  content((8.25, 3.08), text(size: 7.2pt, fill: ink)[栈槽提升])
  line((7.1, 3.35), (7.4, 3.35), stroke: 0.85pt + accent)
  line((9.1, 3.35), (9.45, 3.35), stroke: 0.85pt + accent, mark: (end: ">", size: 0.16))

  // 右框：提升后的寄存器级 SSA
  rect((9.45, 0), (16.75, 6.6), radius: 4pt, stroke: 0.8pt + accent, fill: rgb("#FAFEFF"))
  content((13.1, 6.15), text(weight: "bold", fill: accent)[寄存器级 SSA IR (19 条静态指令)])

  rect((9.8, 4.35), (16.4, 5.65), radius: 3pt, stroke: 0.7pt + accent, fill: soft)
  content((10.0, 5.30), anchor: "west", text(size: 7.2pt, raw("loop_cond:")))
  content((10.0, 4.80), anchor: "west", text(size: 7.0pt, raw("%acc.1 = phi [0,%entry],[%acc.4,%if_merge]")))

  rect((9.8, 2.35), (16.4, 4.00), radius: 3pt, stroke: 0.65pt + ink, fill: white)
  content((10.0, 3.65), anchor: "west", text(size: 7.2pt, raw("then:  %acc.2 = add i32 %acc.1, %step.0")))
  content((10.0, 3.15), anchor: "west", text(size: 7.2pt, raw("else:  %acc.3 = add i32 %acc.1, 1")))
  content((10.0, 2.65), anchor: "west", text(size: 7.1pt, fill: accent, raw("merge: %acc.4 = phi [%acc.2],[%acc.3]")))

  rect((9.8, 1.05), (16.4, 2.00), radius: 3pt, stroke: 0.65pt + ink, fill: white)
  content((10.0, 1.52), anchor: "west", text(size: 7.2pt, raw("end:   ret i32 %acc.1")))

  content((13.1, 0.45), text(size: 7.4pt, fill: accent)[n=10 降至 120 步，0 次访存，补齐 3 条 φ])
})
