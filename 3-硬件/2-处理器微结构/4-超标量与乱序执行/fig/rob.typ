// 重排序缓冲 ROB：KERNEL 在第 9 个周期结束时的快照。蓝色是这一步新加的部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let small(b) = text(size: 6pt, b)
  let sw = 1.2pt + accent
  let arrow = (end: ">", fill: accent, scale: 0.6)
  // 列边界
  let xs = (3.0, 8.4, 11.6, 14.9, 18.4)
  let H = 1.0   // 行高
  let rows = (
    ([mul x1,x10,x10], [p33], [p1], [执行中], false),
    ([addi x2,x1,1], [p34], [p2], [等待], false),
    ([lw x11,4(x0)], [p35], [p11], [已完成], true),
    ([mul x1,x11,x11], [p36], [p33], [执行中], false),
    ([addi x3,x1,2], [p37], [p3], [等待], false),
    ([lw x12,8(x0)], [p38], [p12], [执行中], false),
    ([mul x1,x12,x12], [p39], [p36], [执行中], false),
    ([addi x4,x1,3], [p40], [p4], [等待], false),
  )
  // 表头
  rect((xs.at(0), 0), (xs.at(4), 1.4), fill: accent.lighten(85%), stroke: sw)
  for (i, h) in ([指令], [pd\ #small[新物理寄存器]], [pold\ #small[被覆盖的旧映射]], [状态]).enumerate() {
    content(((xs.at(i) + xs.at(i + 1)) / 2, 0.7), align(center, small(h)))
  }
  for (k, r) in rows.enumerate() {
    let y1 = -k * H
    rect((xs.at(0), y1), (xs.at(4), y1 - H), fill: if r.at(4) { accent.lighten(65%) } else { white }, stroke: 0.8pt + accent)
    for i in range(4) { content(((xs.at(i) + xs.at(i + 1)) / 2, y1 - H / 2), r.at(i)) }
  }
  for i in (1, 2, 3) { line((xs.at(i), 1.4), (xs.at(i), -8 * H), stroke: 0.5pt + accent) }
  // 省略行
  rect((xs.at(0), -8 * H), (xs.at(4), -9 * H), fill: luma(245), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  content(((xs.at(0) + xs.at(4)) / 2, -8.5 * H), [还有 6 条更年轻的指令……])
  // 队头、队尾指针
  line((0.2, -0.5), (xs.at(0), -0.5), stroke: sw, mark: arrow)
  content((0.1, -0.5), text(size: 6.5pt, fill: accent)[rob_head], anchor: "south-west", padding: 0.12)
  line((0.2, -9 * H), (xs.at(0), -9 * H), stroke: sw, mark: arrow)
  content((0.1, -9 * H), text(size: 6.5pt, fill: accent)[rob_tail], anchor: "north-west", padding: 0.12)
  content((0.1, -9 * H - 0.65), small[指向最后一项之后], anchor: "north-west")
  
  // 提交通路
  line((xs.at(4), -0.5), (19.9, -0.5), stroke: sw, mark: arrow)
  rect((19.9, 1.0), (28.4, -2.0), radius: 0.12, stroke: sw, fill: accent.lighten(88%))
  content((24.15, -0.5), align(center)[*提交*\ #small[只有队头的指令完成了才能提交\ 每周期最多 2 条]])
  // 提交时的去向
  line((24.2, -2.0), (24.2, -5.0), stroke: sw, mark: arrow)
  content((24.3, -3.4), text(size: 6pt, fill: accent)[pd], anchor: "west", padding: 0.1)
  rect((22.4, -5.0), (26.0, -6.0), radius: 0.12, stroke: 0.8pt + ink, fill: luma(235))
  content((24.2, -5.5), [*arat*])
  content((24.2, -6.45), small[提交时的重命名表])
  line((27.4, -2.0), (27.4, -5.0), stroke: sw, mark: arrow)
  content((27.5, -3.4), text(size: 6pt, fill: accent)[pold], anchor: "west", padding: 0.1)
  rect((26.4, -5.0), (28.4, -6.0), radius: 0.12, stroke: 0.8pt + ink, fill: luma(235))
  content((27.4, -5.5), [空闲表])
  // lw 已完成但不能提交的说明
  line((xs.at(4), -2.5), (18.9, -2.5), stroke: 0.6pt + accent, mark: (end: ">", fill: accent, scale: 0.5), name: "n")
  content((19.0, -2.3), text(size: 6.5pt)[#align(left)[lw 已完成，但前面\ 的 mul 没完成，\ 不能提交]], anchor: "north-west", padding: 0.0)

  // 循环队列示意
  circle((20.2, -11.0), radius: 1.2, stroke: sw, fill: none)
  for a in range(8) {
    let t = a * 45deg + 22.5deg
    line((20.2 + 1.2 * calc.cos(t), -11.0 + 1.2 * calc.sin(t)), (20.2 + 0.75 * calc.cos(t), -11.0 + 0.75 * calc.sin(t)), stroke: 0.5pt + accent)
  }
  arc((20.2 + 0.5, -11.0), start: 0deg, stop: 270deg, radius: 0.5, stroke: 0.6pt + accent, mark: (end: ">", fill: accent, scale: 0.45))
  content((22.0, -10.3), align(left)[#small[ROB 是循环队列：\ 队尾追上数组末端后，\ 回到数组开头]], anchor: "west")
  content((22.0, -11.9), small[提交后 rob_head 向前移动，释放的项可再分配], anchor: "north-west")
})
