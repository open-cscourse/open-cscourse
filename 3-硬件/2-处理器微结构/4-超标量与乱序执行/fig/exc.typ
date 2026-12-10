// 乱序核中的精确异常：异常在 ROB 队头才处理。蓝色是这一步新加的部分，红色是被作废的指令，灰色是已提交的指令。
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
  let H = 1.3
  let x0 = 3.2
  let x1 = 9.8
  let x2 = 17.0
  // 表头
  rect((x0, 0), (x2, 1.0), fill: luma(225), stroke: 0.8pt + ink)
  content(((x0 + x1) / 2, 0.5), [指令]); content(((x1 + x2) / 2, 0.5), [状态])
  line((x1, 0), (x1, 1.0), stroke: 0.8pt + ink)
  let rows = (
    ([addi x1,x0,9], [已提交], "g"),
    ([mul x2,x1,x1], [已提交], "g"),
    ([illegal，地址 0x14], [已完成，带异常标记，原因 2], "a"),
    ([sw x1,600(x0)], [已完成，不能写内存，作废], "r"),
    ([addi x10,x2,1], [执行中，作废], "r"),
  )
  for (k, r) in rows.enumerate() {
    let y = -k * H
    let (f, s, c, t) = if r.at(2) == "g" { (luma(225), 0.8pt + luma(150), luma(110), 0.8pt + luma(150)) }
      else if r.at(2) == "a" { (accent.lighten(85%), 1.6pt + accent, ink, 0) }
      else { (bad.lighten(92%), 0.8pt + bad, bad, 0) }
    rect((x0, y), (x2, y - H), fill: f, stroke: s)
    line((x1, y), (x1, y - H), stroke: 0.5pt + (if r.at(2) == "r" { bad } else if r.at(2) == "g" { luma(150) } else { accent }))
    content(((x0 + x1) / 2, y - H / 2), text(fill: c, r.at(0)))
    content(((x1 + x2) / 2, y - H / 2), text(fill: c, size: 7pt, r.at(1)))
  }
  // 队头指针
  line((0.2, -2.5 * H), (x0, -2.5 * H), stroke: sw, mark: arrow)
  content((0.1, -2.5 * H), text(size: 6.5pt, fill: accent)[rob_head], anchor: "south-west", padding: 0.12)
  // 已提交的括注
  content((x0 - 0.15, -1.0 * H), text(size: 6pt, fill: luma(110))[已写入程序员\ 可见的状态], anchor: "east")

  // 处理步骤
  let steps = (
    (-2.25, [① 把异常指令的地址 0x14 写进 mepc，把原因 2 写进 mcause]),
    (-5.05, [② 冲刷 ROB 里全部尚未提交的指令，重命名表恢复成提交时的那一份]),
    (-7.85, [③ PC 改为 mtvec 里的处理程序入口，取指重新开始]),
  )
  for (k, s) in steps.enumerate() {
    rect((19.8, s.at(0)), (29.2, s.at(0) - 2.0), radius: 0.12, stroke: sw, fill: accent.lighten(88%))
    content((24.5, s.at(0) - 1.0), box(width: 8.6cm * 0.6, align(left, s.at(1))))
    if k < 2 {
      line((24.5, s.at(0) - 2.0), (24.5, steps.at(k + 1).at(0)), stroke: sw, mark: arrow)
    }
  }
  line((x2, -2.5 * H), (19.8, -2.5 * H), stroke: sw, mark: arrow)
  // 冲刷括号
  line((x2 + 0.5, -3 * H), (x2 + 0.9, -3 * H), (x2 + 0.9, -5 * H), (x2 + 0.5, -5 * H), stroke: sw)
  line((x2 + 0.9, -5.4), (19.8, -5.4), stroke: sw, mark: arrow)

  // 说明文字
  content((0.1, -7.4), box(width: 10cm, align(left)[
    异常指令即使很早就发现了问题，也要等到前面的指令都提交以后才处理，所以程序员看到的状态与顺序执行时一样。

    它后面的 sw 虽然已经算好，但内存只在提交时才被改写，所以内存没有被污染。
  ]), anchor: "north-west")
})
