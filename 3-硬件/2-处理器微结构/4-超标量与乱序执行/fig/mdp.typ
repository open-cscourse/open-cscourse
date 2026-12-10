// 内存相关预测：两个并排的时间线小图。蓝色是预测器带来的新部分，红色是预测失败与冲刷。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let small(b) = text(size: 6.5pt, b)
  let H = 1.4
  let ysw = 0
  let ylw = -3.4
  let bar(x0, c0, c1, y, body, stroke: 0.8pt + ink, fill: white) = {
    rect((x0 + c0 * 0.82, y + H / 2), (x0 + c1 * 0.82, y - H / 2), radius: 0.1, stroke: stroke, fill: fill)
    content((x0 + (c0 + c1) * 0.41, y), align(center, small(body)))
  }
  let cx(x0, c) = x0 + c * 0.82
  let frame(x0, name) = {
    content((x0 - 1.5, 2.0), text(size: 7.5pt, weight: "bold", fill: luma(110), name), anchor: "west")
    content((x0 - 0.2, ysw), [sw], anchor: "east")
    content((x0 - 0.2, ylw), [lw], anchor: "east")
    line((x0, -7.6), (cx(x0, 15.2), -7.6), stroke: 0.6pt + luma(140), mark: (end: ">", fill: luma(140), scale: 0.5))
    content((cx(x0, 15.2), -7.6), small(text(fill: luma(110))[周期]), anchor: "south-east", padding: 0.1)
  }

  // ===== 左图 =====
  let xa = 1.6
  frame(xa, [地址相同，预测失败])
  bar(xa, 0, 9, ysw, [sw 的地址依赖长延迟的 mul], fill: luma(235))
  bar(xa, 9, 10.5, ysw, [地址], fill: luma(245))
  bar(xa, 1, 6, ylw, [lw 推测发射\ 先读内存])
  content((cx(xa, 6.2), ylw), text(size: 6.5pt, fill: bad)[读到旧值], anchor: "west")
  bar(xa, 10.5, 15, ylw, [lw 重放], stroke: 0.8pt + ink)
  // 地址比较：向下的红色虚线，再接冲刷弯箭头
  line((cx(xa, 9.75), ysw - H / 2), (cx(xa, 9.75), ylw - H / 2 - 0.05), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((cx(xa, 9.95), -1.7), text(size: 6.5pt, fill: bad)[地址相同，lw 读错了], anchor: "west")
  bezier((cx(xa, 9.75), ylw - H / 2), (cx(xa, 3.5), ylw - H / 2), (cx(xa, 8), -6.2), (cx(xa, 5), -6.2),
    stroke: 1.2pt + bad, mark: (end: ">", fill: bad, scale: 0.6))
  content((cx(xa, 6.6), -5.95), text(size: 6.5pt, fill: bad)[冲刷并重放], anchor: "north")
  content((xa - 1.5, -8.3), box(width: 7.3cm, align(left)[没有预测器时，每次冲突都要付出冲刷并重放的代价。]), anchor: "north-west")

  // ===== 右图 =====
  let xb = 17.0
  frame(xb, [学会之后])
  bar(xb, 0, 9, ysw, [sw 的地址依赖长延迟的 mul], fill: luma(235))
  bar(xb, 9, 10.5, ysw, [地址], fill: luma(245))
  let sb = 1.2pt + accent
  bar(xb, 10.5, 15, ylw, [lw 等地址算出\ 后发射，前递], stroke: sb, fill: accent.lighten(88%))
  line((cx(xb, 10.5), ysw - H / 2), (cx(xb, 10.5), ylw + H / 2), stroke: sb, mark: (end: ">", fill: accent, scale: 0.6))
  // 预测器表
  rect((cx(xb, 2.5), -4.6), (cx(xb, 10.2), -6.7), radius: 0.1, stroke: sb, fill: white)
  rect((cx(xb, 2.5), -4.6), (cx(xb, 10.2), -5.5), radius: 0.1, stroke: sb, fill: accent.lighten(85%))
  content((cx(xb, 6.35), -5.05), small[预测器表])
  content((cx(xb, 6.35), -6.1), small[lw 的地址标记为依赖 sw])
  line((cx(xb, 10.2), -5.6), (cx(xb, 12.5), -5.6), (cx(xb, 12.5), ylw - H / 2), stroke: sb, mark: (end: ">", fill: accent, scale: 0.6))
  content((cx(xb, 10.4), -5.6), text(size: 6.5pt, fill: accent)[发射前查表], anchor: "north-west", padding: 0.1)
  content((xb - 1.5, -8.3), box(width: 7.3cm, align(left)[用一个小表换来冲突时的等待、无冲突时的并行。]), anchor: "north-west")
})
