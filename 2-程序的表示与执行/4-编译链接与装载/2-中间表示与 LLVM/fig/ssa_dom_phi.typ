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

  // 左半：支配树（实线）与支配边界 DF（红色虚线）
  rect((0, 0), (8.1, 7.3), radius: 4pt, stroke: 0.7pt + rgb("#B8C7D0"), fill: rgb("#FAFCFD"))
  content((4.05, 6.85), text(weight: "bold", fill: ink)[支配树 idom 与支配边界 DF])

  let dnode(cx, cy, lbl, hi: false) = {
    let sc = if hi { bad } else { accent }
    let fc = if hi { rgb("#FFF2F2") } else { soft }
    rect((cx - 1.05, cy - 0.34), (cx + 1.05, cy + 0.34), radius: 3pt, stroke: 0.75pt + sc, fill: fc)
    content((cx, cy), text(size: 7.8pt, weight: "bold", raw(lbl)))
  }

  dnode(4.05, 5.95, "entry")
  dnode(4.05, 4.55, "loop_cond", hi: true)
  dnode(2.65, 3.15, "loop_body")
  dnode(6.15, 3.15, "loop_end")
  dnode(1.30, 1.45, "then_blk")
  dnode(3.95, 1.45, "else_blk")
  dnode(6.60, 1.45, "if_merge", hi: true)

  // idom 实线
  line((4.05, 5.61), (4.05, 4.89), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((3.65, 4.21), (2.85, 3.49), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((4.45, 4.21), (5.85, 3.49), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((2.25, 2.81), (1.45, 1.79), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((2.75, 2.81), (3.80, 1.79), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))
  line((3.15, 2.81), (6.15, 1.79), stroke: 0.8pt + ink, mark: (end: ">", size: 0.14))

  // DF 虚线
  line((1.30, 1.11), (1.30, 0.55), (6.60, 0.55), (6.60, 1.11), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: (end: ">", size: 0.14))
  line((3.95, 1.11), (3.95, 0.72), (6.35, 0.72), (6.35, 1.11), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: (end: ">", size: 0.14))
  content((3.9, 0.30), text(size: 7.3pt, fill: bad)[第 1 轮 DF: 汇合于 if_merge])

  line((7.35, 1.79), (7.75, 1.79), (7.75, 4.55), (5.10, 4.55), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: (end: ">", size: 0.14))
  content((6.55, 4.88), text(size: 7.3pt, fill: bad)[第 2 轮 DF])

  // 右半：两轮迭代插入 3 条 phi 与版本重命名
  rect((8.45, 0), (16.75, 7.3), radius: 4pt, stroke: 0.7pt + rgb("#A5D2DA"), fill: white)
  content((12.6, 6.85), text(weight: "bold", fill: accent)[SSA 版本拆分与 φ 汇合指令])

  rect((8.75, 4.65), (16.45, 6.30), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((8.98, 6.0), anchor: "west", text(weight: "bold", size: 7.6pt, fill: accent)[loop_cond 块首 (第 2 轮补齐 φ):])
  content((8.98, 5.48), anchor: "west", text(size: 6.9pt, raw("%acc.1 = phi [0,%entry], [%acc.4,%if_merge]")))
  content((8.98, 5.00), anchor: "west", text(size: 6.9pt, raw("%i.1   = phi [0,%entry], [%i.2,  %if_merge]")))

  rect((8.75, 3.05), (12.48, 4.15), radius: 3pt, stroke: 0.7pt + ink, fill: rgb("#F6F8F9"))
  content((10.61, 3.82), text(weight: "bold", size: 7.5pt, raw("then_blk")))
  content((10.61, 3.36), text(size: 6.7pt, raw("%acc.2 = %acc.1 + %step.0")))

  rect((12.78, 3.05), (16.45, 4.15), radius: 3pt, stroke: 0.7pt + ink, fill: rgb("#F6F8F9"))
  content((14.61, 3.82), text(weight: "bold", size: 7.5pt, raw("else_blk")))
  content((14.61, 3.36), text(size: 6.7pt, raw("%acc.3 = %acc.1 + 1")))

  line((10.61, 3.05), (11.45, 2.35), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  line((14.61, 3.05), (13.75, 2.35), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))

  rect((8.75, 0.85), (16.45, 2.35), radius: 3pt, stroke: 0.8pt + bad, fill: rgb("#FFF5F5"))
  content((8.98, 2.02), anchor: "west", text(weight: "bold", size: 7.6pt, fill: bad)[if_merge 块首 (第 1 轮插入 φ，触发第 2 轮):])
  content((8.98, 1.52), anchor: "west", text(size: 6.7pt, raw("%acc.4 = phi [%acc.2,%then_blk], [%acc.3,%else_blk]")))
  content((8.98, 1.08), anchor: "west", text(size: 6.9pt, raw("%i.2   = add %i.1, 1")))

  content((12.6, 0.35), text(size: 7.4pt, fill: muted)[每个名字仅赋值一次，使用点直接指向唯一定义指令])
})
