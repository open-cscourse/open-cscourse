// 分支误预测后用检查点恢复：上半是 beq 重命名时保存检查点，下半是预测错误时恢复。
// 蓝色是这一步新加的检查点缓冲和恢复通路，红色是被作废的指令。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let small(b) = text(size: 6pt, b)
  let sw = 1.2pt + accent
  let arrow = (end: ">", fill: accent, scale: 0.6)
  let H = 1.0
  let cell(x0, x1, y, body, fill: none, stroke: 0.8pt + ink) = {
    rect((x0, y), (x1, y - H), fill: fill, stroke: stroke)
    content(((x0 + x1) / 2, y - H / 2), body)
  }
  let title(x, y, body) = content((x, y), text(size: 7.5pt, weight: "bold", fill: luma(110), body), anchor: "west")

  // ===== 上半：保存检查点 =====
  title(0, 1.2, [重命名 beq x3,x9,+8 时保存检查点])
  // 重命名表 RAT
  cell(0, 7.6, 0, [重命名表 RAT], fill: luma(225))
  for (k, r) in (([x1], [p36]), ([x3], [p37]), ([x5], [p20])).enumerate() {
    cell(0, 2.6, -1 - k, r.at(0), fill: luma(235)); cell(2.6, 7.6, -1 - k, r.at(1), fill: luma(235))
  }
  cell(0, 4.4, -4, [空闲表队头], fill: luma(235)); cell(4.4, 7.6, -4, [p41], fill: luma(235))
  // 检查点缓冲
  let cs = 1.2pt + accent
  content((10.6, 0.5), text(size: 7pt, fill: accent, weight: "bold")[检查点缓冲], anchor: "west")
  cell(10.6, 18.2, -0.2, [检查点 0], fill: accent.lighten(85%), stroke: cs)
  for (k, r) in (([x1], [p36]), ([x3], [p37]), ([x5], [p20])).enumerate() {
    cell(10.6, 13.2, -1.2 - k, r.at(0), stroke: cs); cell(13.2, 18.2, -1.2 - k, r.at(1), stroke: cs)
  }
  cell(10.6, 15.0, -4.2, [空闲表队头], stroke: cs); cell(15.0, 18.2, -4.2, [p41], stroke: cs)
  line((7.6, -2.2), (10.6, -2.2), stroke: sw, mark: arrow)
  content((9.1, -2.2), text(size: 6pt, fill: accent)[保存副本], anchor: "south", padding: 0.1)
  // 随后重命名的错误路径指令
  title(20.4, 1.2, [随后重命名的指令])
  cell(20.4, 26.2, 0, [指令], fill: luma(225)); cell(26.2, 29.2, 0, [pd], fill: luma(225))
  for (k, r) in (([addi x5,x5,1], [p41]), ([addi x1,x1,4], [p42]), ([addi x2,x2,-1], [p43])).enumerate() {
    cell(20.4, 26.2, -1 - k, r.at(0), stroke: 0.8pt + bad); cell(26.2, 29.2, -1 - k, r.at(1), stroke: 0.8pt + bad)
  }
  content((24.8, -4.5), small[空闲表队头由 p41 变为 p44], anchor: "center")

  // ===== 下半：恢复 =====
  let T = -8.2
  title(0, T + 1.2, [预测错误时恢复])
  cell(0, 2.4, T, [], fill: luma(225)); cell(2.4, 5.0, T, [当前], fill: luma(225)); cell(5.0, 7.6, T, [恢复后], fill: luma(225), stroke: 0.8pt + accent)
  content((1.2, T - 0.5), [RAT])
  let cur = (([x1], [p42], [p36]), ([x3], [p37], [p37]), ([x5], [p41], [p20]))
  for (k, r) in cur.enumerate() {
    let y = T - 1 - k
    cell(0, 2.4, y, r.at(0), fill: luma(235))
    cell(2.4, 5.0, y, if r.at(1) == r.at(2) { r.at(1) } else { text(fill: bad, strike(r.at(1))) }, fill: luma(235))
    cell(5.0, 7.6, y, text(fill: accent, weight: "bold", r.at(2)), fill: accent.lighten(90%), stroke: 0.8pt + accent)
  }
  cell(0, 2.4, T - 4, [队头], fill: luma(235))
  cell(2.4, 5.0, T - 4, text(fill: bad, strike[p44]), fill: luma(235))
  cell(5.0, 7.6, T - 4, text(fill: accent, weight: "bold")[p41], fill: accent.lighten(90%), stroke: 0.8pt + accent)
  content((3.8, T - 5.5), small[空闲表队头退回], anchor: "center")
  // 检查点 0（保存的副本）和拷回通路
  cell(10.6, 18.2, T - 0.2, [检查点 0], fill: accent.lighten(85%), stroke: cs)
  for (k, r) in (([x1], [p36]), ([x3], [p37]), ([x5], [p20])).enumerate() {
    cell(10.6, 13.2, T - 1.2 - k, r.at(0), stroke: cs); cell(13.2, 18.2, T - 1.2 - k, r.at(1), stroke: cs)
  }
  cell(10.6, 15.0, T - 4.2, [空闲表队头], stroke: cs); cell(15.0, 18.2, T - 4.2, [p41], stroke: cs)
  line((10.6, T - 2.7), (7.6, T - 2.7), stroke: sw, mark: arrow)
  content((9.1, T - 2.7), text(size: 6pt, fill: accent)[拷回], anchor: "south", padding: 0.1)
  // ROB 与队尾
  cell(21.6, 29.2, T, [重排序缓冲 ROB], fill: luma(225))
  cell(21.6, 29.2, T - 1, [beq x3,x9,+8])
  for (k, t) in ([addi x5,x5,1], [addi x1,x1,4], [addi x2,x2,-1]).enumerate() {
    let y = T - 2 - k
    cell(21.6, 29.2, y, text(fill: bad, strike(t)), stroke: 0.8pt + bad, fill: bad.lighten(92%))
  }
  line((19.8, T - 2), (21.6, T - 2), stroke: sw, mark: arrow)
  content((21.3, T - 2), text(size: 6pt, fill: accent)[rob_tail], anchor: "south-east", padding: 0.12)
  line((19.8, T - 5), (21.6, T - 5), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((21.3, T - 5), text(size: 6pt, fill: bad)[原队尾], anchor: "south-east", padding: 0.12)
  content((21.6, T - 5.9), text(size: 6.5pt, fill: accent)[rob_tail 退回到 beq 之后一项], anchor: "west")
  content((21.6, T - 6.7), text(size: 6.5pt, fill: bad)[发射队列里它们的表项也作废], anchor: "west")
  content((21.6, T - 7.5), text(size: 6.5pt, fill: accent)[取指从正确的地址重新开始], anchor: "west")
})
