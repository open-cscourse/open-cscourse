// 串口接收器。v=diagram：状态转移图；v=hw：用状态寄存器和组合逻辑实现的框图。
// 状态转移图是这一步新加的内容，全部是蓝色；框图中寄存器是黑色，由真值表生成的组合逻辑是蓝色。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "diagram")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  if v == "diagram" {
    let st(x, name, sub) = {
      circle((x, 0), radius: 1.25, stroke: 1.1pt + a, fill: white)
      lab((x, 0.25), text(weight: "bold", name), col: a, anchor: "center", size: 8pt)
      lab((x, -0.4), sub, col: a, anchor: "center", size: 6.5pt)
    }
    st(0, [空闲], [IDLE]); st(7, [收数据位], [DATA]); st(14, [停止位], [STOP])
    let arrow(..pts) = line(..pts, stroke: 1.1pt + a, mark: (end: ">", fill: a, scale: 0.7))
    // 空闲到收数据位、收数据位到停止位
    arrow((1.25, 0), (5.75, 0)); lab((3.5, 0.1), [rx 为 0，起始位], col: a, anchor: "south", size: 7pt)
    arrow((8.25, 0), (12.75, 0)); lab((10.5, 0.1), [已收到第 8 位], col: a, anchor: "south", size: 7pt)
    // 自环
    bezier((-0.7, 1.05), (0.7, 1.05), (-1.4, 3.0), (1.4, 3.0), stroke: 1.1pt + a, mark: (end: ">", fill: a, scale: 0.7))
    lab((0, 2.6), [rx 为 1，继续等待], col: a, anchor: "south", size: 7pt)
    bezier((6.3, 1.05), (7.7, 1.05), (5.6, 3.0), (8.4, 3.0), stroke: 1.1pt + a, mark: (end: ">", fill: a, scale: 0.7))
    lab((7, 2.6), [数据位少于 8 个，移入 rx], col: a, anchor: "south", size: 7pt)
    // 从停止位回到空闲的转移从下方绕回去。
    bezier((14, -1.25), (0, -1.25), (14, -4.2), (0, -4.2), stroke: 1.1pt + a, mark: (end: ">", fill: a, scale: 0.7))
    lab((7, -3.55), [无论 rx 是什么都回到空闲；rx 为 1 时输出 done，否则是帧错误], col: a, anchor: "north", size: 7pt)
  } else {
    // 次态逻辑与状态寄存器
    rect((2.0, -1.0), (5.5, 2.6), stroke: 1.1pt + a, fill: white)
    lab((3.75, 1.6), [次态逻辑], col: a, anchor: "center", size: 8pt)
    lab((3.75, 0.8), [组合电路], col: a, anchor: "center", size: 6.5pt)
    rect((7.5, -1.0), (10.0, 2.6), stroke: 1.1pt + ink, fill: white)
    lab((8.75, 1.6), [状态寄存器], anchor: "center", size: 8pt)
    lab((8.75, 0.8), [5 个触发器], anchor: "center", size: 6.5pt)
    line((8.35, -1.0), (8.75, -0.6), (9.15, -1.0), stroke: 1.1pt + ink)
    wire(ink, (8.75, -1.0), (8.75, -1.6)); lab((8.75, -1.65), [时钟], anchor: "north", size: 6.5pt)
    awire(a, (5.5, 1.8), (7.5, 1.8))
    awire(ink, (10.0, 1.8), (11.2, 1.8), (11.2, 3.5), (1.2, 3.5), (1.2, 1.8), (2.0, 1.8)); dot((10.6, 1.8), ink)
    lab((6.2, 3.65), [状态], anchor: "south", size: 7pt)
    // 输入 rx 同时进次态逻辑和输出逻辑
    awire(a, (-0.6, 0.0), (2.0, 0.0)); lab((-0.7, 0.0), [输入 rx], col: a, anchor: "east")
    dot((0.4, 0.0), a); awire(a, (0.4, 0.0), (0.4, -4.4), (3.0, -4.4))
    // 输出逻辑
    rect((3.0, -5.4), (6.0, -3.4), stroke: 1.1pt + a, fill: white)
    lab((4.5, -4.4), [输出逻辑], col: a, anchor: "center", size: 8pt)
    // 状态也送到输出逻辑
    awire(ink, (10.6, 1.8), (10.6, -4.4), (6.0, -4.4))
    awire(a, (4.5, -5.4), (4.5, -6.0)); lab((4.5, -6.05), [shift 与 done], col: a, anchor: "north", size: 7pt)
  }
})
