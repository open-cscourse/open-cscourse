// 名字相关：左半是没有重命名时的 RAW、WAW、WAR，右半是重命名之后只剩真依赖。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let node(p, body, c: ink) = {
    rect((p.at(0) - 2.7, p.at(1) - 0.6), (p.at(0) + 2.7, p.at(1) + 0.6), radius: 0.12,
      stroke: (if c == accent { 1.4pt } else { 0.8pt }) + c, fill: if c == accent { accent.lighten(90%) } else { luma(245) })
    content(p, raw(body))
  }
  let arr(c, dash: none, ..pts) = line(..pts, stroke: (paint: c, thickness: 1pt, dash: dash),
    mark: (end: ">", fill: c, scale: 0.6))
  let lbl(p, body, c: ink, anchor: "center") = content(p, text(size: 6.5pt, fill: c, weight: "bold", body), anchor: anchor)

  // 左半：没有重命名
  let (a1, a2, b1, b2) = ((3.0, 0), (3.0, -3.2), (11.4, 0), (11.4, -3.2))
  content((7.2, 2.0), text(weight: "bold")[没有重命名])
  node(a1, "mul x1,x10,x10"); node(a2, "addi x2,x1,1")
  node(b1, "mul x1,x11,x11"); node(b2, "addi x3,x1,2")
  arr(ink, (3.0, -0.6), (3.0, -2.6)); lbl((3.3, -1.6), [RAW], anchor: "west")
  arr(ink, (11.4, -0.6), (11.4, -2.6)); lbl((11.7, -1.6), [RAW], anchor: "west")
  arr(bad, dash: "dashed", (5.7, 0), (8.7, 0)); lbl((7.2, 0.45), [WAW], c: bad)
  arr(bad, dash: "dashed", (5.7, -2.9), (8.9, -0.55)); lbl((7.4, -2.5), [WAR], c: bad)

  // 分隔线
  line((14.9, 2.4), (14.9, -4.2), stroke: 0.6pt + luma(190))

  // 右半：重命名之后
  let off = 16.8
  let (c1, c2, d1, d2) = ((off + 3.0, 0), (off + 3.0, -3.2), (off + 11.4, 0), (off + 11.4, -3.2))
  content((off + 7.2, 2.0), text(weight: "bold", fill: accent)[重命名之后])
  node(c1, "mul p33,p32,p32", c: accent); node(c2, "addi p34,p33,1", c: accent)
  node(d1, "mul p36,p35,p35", c: accent); node(d2, "addi p37,p36,2", c: accent)
  arr(ink, (off + 3.0, -0.6), (off + 3.0, -2.6)); lbl((off + 3.3, -1.6), [RAW], anchor: "west")
  arr(ink, (off + 11.4, -0.6), (off + 11.4, -2.6)); lbl((off + 11.7, -1.6), [RAW], anchor: "west")
  content((off + 7.2, -1.6), align(center, text(size: 6.5pt, fill: accent)[两组互不相关，\ 可以并行]))

  content((15.0, -5.6), [假依赖只是因为名字相同，不是数据真的要从一条指令流向另一条。])
})
