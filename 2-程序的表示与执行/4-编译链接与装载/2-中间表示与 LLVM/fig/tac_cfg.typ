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

  // 左侧：线性三地址码与首指令切分点
  rect((0, 0.2), (6.4, 8.2), radius: 4pt, stroke: 0.7pt + rgb("#B8C7D0"), fill: rgb("#FAFCFD"))
  content((3.2, 7.8), text(weight: "bold", fill: ink)[三地址码与首指令切分 (18 条)])

  let tac_rows = (
    (7.1, "entry:", "scale=2*3; step=scale+4"),
    (6.0, "loop_cond:", "cmp0 = lt i, n; br_cond"),
    (4.9, "loop_body:", "cmp1 = lt i, 4; br_cond"),
    (3.8, "then_blk:", "acc = add acc, step; br"),
    (2.7, "else_blk:", "acc = add acc, 1; br"),
    (1.6, "if_merge:", "i = i + 1; br loop_cond"),
    (0.65, "loop_end:", "ret acc"),
  )
  for (y, lbl, body) in tac_rows {
    line((0.25, y + 0.36), (6.15, y + 0.36), stroke: (paint: accent, thickness: 0.5pt, dash: "dashed"))
    content((0.32, y), anchor: "west", text(weight: "bold", fill: accent, size: 7.4pt, raw(lbl)))
    content((1.98, y), anchor: "west", text(size: 7.1pt, fill: ink, raw(body)))
  }

  line((6.5, 4.2), (7.2, 4.2), stroke: 1.0pt + accent, mark: (end: ">", size: 0.18))

  // 右侧：7 个基本块控制流图（8 条有向边）
  rect((7.3, 0.2), (16.6, 8.2), radius: 4pt, stroke: 0.7pt + rgb("#A5D2DA"), fill: white)
  content((11.95, 7.8), text(weight: "bold", fill: accent)[控制流图 CFG (7 个基本块，8 条跳转边)])

  let blk(cx, cy, w, title, sub, stroke_c: accent, fill_c: soft) = {
    rect((cx - w / 2, cy - 0.42), (cx + w / 2, cy + 0.42), radius: 3pt, stroke: 0.75pt + stroke_c, fill: fill_c)
    content((cx, cy + 0.13), text(weight: "bold", size: 8pt, raw(title)))
    content((cx, cy - 0.18), text(size: 7.3pt, fill: muted, sub))
  }

  blk(11.4, 6.85, 3.1, "entry", "初始化 6 条赋值 + br")
  blk(11.4, 5.45, 3.1, "loop_cond", "判断 i < n")
  blk(15.0, 5.45, 2.2, "loop_end", "ret acc", stroke_c: ink, fill_c: rgb("#F1F4F6"))
  blk(11.4, 4.05, 3.1, "loop_body", "判断 i < 4")
  blk(9.35, 2.55, 2.6, "then_blk", "acc = acc + step", stroke_c: bad, fill_c: rgb("#FFF4F4"))
  blk(13.45, 2.55, 2.6, "else_blk", "acc = acc + 1", stroke_c: bad, fill_c: rgb("#FFF4F4"))
  blk(11.4, 1.05, 3.1, "if_merge", "i = i + 1")

  // 有向边
  line((11.4, 6.43), (11.4, 5.87), stroke: 0.75pt + ink, mark: (end: ">", size: 0.15))
  line((12.95, 5.45), (13.9, 5.45), stroke: 0.75pt + bad, mark: (end: ">", size: 0.15))
  content((13.42, 5.72), text(size: 7.2pt, fill: bad)[假])

  line((11.4, 5.03), (11.4, 4.47), stroke: 0.75pt + accent, mark: (end: ">", size: 0.15))
  content((11.72, 4.75), text(size: 7.2pt, fill: accent)[真])

  line((10.6, 3.63), (9.5, 2.97), stroke: 0.75pt + accent, mark: (end: ">", size: 0.15))
  line((12.2, 3.63), (13.3, 2.97), stroke: 0.75pt + ink, mark: (end: ">", size: 0.15))

  line((9.5, 2.13), (10.6, 1.47), stroke: 0.75pt + ink, mark: (end: ">", size: 0.15))
  line((13.3, 2.13), (12.2, 1.47), stroke: 0.75pt + ink, mark: (end: ">", size: 0.15))

  // 循环回边
  line((9.85, 1.05), (7.75, 1.05), (7.75, 5.45), (9.85, 5.45), stroke: 0.85pt + accent, mark: (end: ">", size: 0.16))
  content((7.92, 4.25), anchor: "west", text(size: 7.4pt, fill: accent)[循环回边])
})
