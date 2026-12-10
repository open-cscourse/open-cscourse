// 一个真实乱序核（参照 BOOM 与香山）的整体结构，横向排布。只有分支误预测的反馈用红色。
#import "@preview/cetz:0.5.3": canvas, draw
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#let p = 1.5 // 行距
#let bh = 0.58 // 方框半高
#let Y(r) = -r * p
#canvas(length: 0.55cm, {
  import draw: *
  let box(x0, x1, r, body) = {
    rect((x0, Y(r) - bh), (x1, Y(r) + bh), fill: white, stroke: 0.8pt + ink, radius: 0.1)
    content(((x0 + x1) / 2, Y(r)), align(center, body))
  }
  let group(x0, x1, r0, r1, label) = {
    rect((x0, Y(r1) - bh - 0.9), (x1, Y(r0) + bh + 0.3), fill: luma(243), stroke: 0.6pt + luma(200), radius: 0.15)
    content(((x0 + x1) / 2, Y(r1) - bh - 0.5), text(weight: "bold", label))
  }
  let mk = (end: ">", fill: ink, scale: 0.7)
  let arr(..pts) = line(..pts, stroke: 0.8pt + ink, mark: mk)
  let pl(..pts) = line(..pts, stroke: 0.8pt + ink)
  let sm(t) = text(size: 6.5pt, t)

  group(-0.4, 8.8, 0, 2, [取指前端])
  group(10.0, 15.6, 1, 7, [乱序引擎])
  group(16.6, 31.6, 2, 6, [执行与访存])

  // 前端：左列向下，再经取指缓冲向上接译码
  box(0, 3.9, 0, [分支预测器\ #sm[含 BTB 与返回地址栈]])
  box(0, 3.9, 1, [取指目标队列])
  box(0, 3.9, 2, [指令缓存])
  box(4.9, 8.4, 2, [取指缓冲])
  box(4.9, 8.4, 1, [译码])
  arr((1.95, Y(0) - bh), (1.95, Y(1) + bh))
  arr((1.95, Y(1) - bh), (1.95, Y(2) + bh))
  arr((3.9, Y(2)), (4.9, Y(2)))
  arr((6.65, Y(2) + bh), (6.65, Y(1) - bh))

  // 乱序引擎
  box(10.4, 15.2, 1, [重命名与分派\ #sm[重命名表和空闲表]])
  box(11.6, 15.2, 2, [整数发射队列])
  box(11.6, 15.2, 3, [浮点发射队列])
  box(11.6, 15.2, 4, [访存发射队列])
  box(11.6, 15.2, 6, [重排序缓冲 ROB])
  box(10.4, 15.2, 7, [提交状态与异常处理])
  arr((8.4, Y(1)), (10.4, Y(1)))
  pl((10.8, Y(1) - bh), (10.8, Y(6)))
  for r in (2, 3, 4, 6) { arr((10.8, Y(r)), (11.6, Y(r))) }
  arr((13.4, Y(6) - bh), (13.4, Y(7) + bh))

  // 执行与访存
  box(17.0, 20.2, 2, [整数寄存器堆])
  box(21.0, 25.2, 2, [整数 ALU、分支\ #sm[与乘除法器]])
  box(17.0, 20.2, 3, [浮点寄存器堆])
  box(21.0, 25.2, 3, [浮点单元])
  box(17.0, 20.2, 4, [寄存器堆])
  box(21.0, 25.2, 4, [地址生成])
  box(26.0, 30.4, 4, [load 与 store 队列])
  box(26.0, 30.4, 5, [数据缓存与 TLB])
  for r in (2, 3, 4) {
    arr((15.2, Y(r)), (17.0, Y(r)))
    arr((20.2, Y(r)), (21.0, Y(r)))
  }
  arr((25.2, Y(4)), (26.0, Y(4)))
  arr((27.5, Y(4) - bh), (27.5, Y(5) + bh))
  arr((28.9, Y(5) + bh), (28.9, Y(4) - bh))

  // 写回总线
  pl((25.2, Y(2)), (31.2, Y(2)), (31.2, Y(6)), (15.2, Y(6)), mark: mk)
  pl((25.2, Y(3)), (31.2, Y(3)))
  pl((30.4, Y(4)), (31.2, Y(4)))
  content((23.0, Y(6) + 0.4), [写回])

  // 分支误预测反馈（红色）
  let ytop = Y(0) + bh + 1.0
  let rm = (end: ">", fill: bad, scale: 0.7)
  line((23.1, Y(2) + bh), (23.1, ytop), (1.95, ytop), (1.95, Y(0) + bh), stroke: 1pt + bad, mark: rm)
  line((12.8, ytop), (12.8, Y(1) + bh), stroke: 1pt + bad, mark: rm)
  content((14.5, ytop + 0.45), text(fill: bad)[分支预测错误])
  content((2.1, Y(0) + bh + 0.5), anchor: "west", text(size: 6.5pt, fill: bad)[重定向])
  content((12.95, Y(1) + bh + 0.55), anchor: "west", text(size: 6.5pt, fill: bad)[恢复检查点])
})
