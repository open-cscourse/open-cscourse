// 线程的取指时间线：横向是时钟周期，每个格子是这个周期里该线程是否取指。
// 数据来自模拟器 t0、t1、t2 的逐周期踪迹：两个线程各执行同一个计数器循环 2 次（n=2），每次 lw 的延迟为 12 个周期。
// F 表示取到了后来真正完成的指令，X 表示取到了后来被作废的指令，W 表示线程正在等待数据，点表示没有取指。
// 用法：typst compile --root <仓库根> --input fig=compare lanes.typ lanes-compare.svg
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#let which = sys.inputs.at("fig", default: "compare")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let seq_a = "FFFX.WWWWWWWWWWWWFFFFFX.FX.WWWWWWWWWWWWFFFF...."
#let fine = ("F.F.F.XWWWWWWWWWWWW.F.F.F.F.F...F.XWWWWWWWWWWWW.F.F.F.F.....", ".F.F.F.XWWWWWWWWWWWW.F.F.F.F.F...F.XWWWWWWWWWWWW.F.F.F.F....")
#let coarse = ("FFFX.WWWWWWWWWWWWFFFFFX.FX.WWWWWWWWWWWWFFFF...............", "......FFFX.WWWWWWWWWWWW.....FFFFFX.FX.WWWWWWWWWWWWFFFF....")
// 每组：名称、各条泳道（标签、取指序列、起始周期、是否为新增的线程）、完成的周期
#let seq = (name: [顺序执行：先运行线程 A，再运行线程 B], done: 94,
  lanes: (([A], seq_a, 0, 0), ([B], seq_a, 47, 1)))
#let fg = (name: [细粒度多线程：两个线程轮流取指], done: 60,
  lanes: (([A], fine.at(0), 0, 0), ([B], fine.at(1), 0, 1)))
#let cg = (name: [粗粒度多线程：当前线程遇到缺失才让出], done: 58,
  lanes: (([A], coarse.at(0), 0, 0), ([B], coarse.at(1), 0, 1)))
#let groups = if which == "compare" { (seq, fg, cg) } else if which == "fine" { (seq, fg) } else { (seq, cg) }

#let u = 0.2      // 一个周期的宽度
#let h = 0.5      // 泳道高度
#canvas(length: 0.7cm, {
  import draw: *
  let y = 0
  for g in groups {
    content((0, y), anchor: "west", text(weight: "bold", g.name))
    y -= 0.9
    let ytop = y
    for (lab, s, t0, who) in g.lanes {
      content((-0.3, y), anchor: "east", text(fill: if who == 1 { accent } else { ink }, lab))
      for (i, ch) in s.clusters().enumerate() {
        let x = (t0 + i) * u
        let col = if who == 1 { accent } else { ink.lighten(35%) }
        if ch == "F" { rect((x, y - h / 2), (x + u, y + h / 2), fill: col, stroke: 0.3pt + white) }
        else if ch == "X" { rect((x, y - h / 2), (x + u, y + h / 2), fill: bad, stroke: 0.3pt + white) }
        else if ch == "W" { rect((x, y - h / 2), (x + u, y + h / 2), fill: luma(225), stroke: 0.3pt + white) }
      }
      y -= 0.75
    }
    let xd = g.done * u
    line((xd, ytop + 0.4), (xd, y + 0.4), stroke: (paint: ink, thickness: 0.6pt, dash: "dashed"))
    content((xd + 0.15, ytop), anchor: "west", text(size: 6.5pt)[第 #g.done 个周期完成])
    y -= 0.5
  }
  line((0, y + 0.2), (94 * u + 0.2, y + 0.2), stroke: 0.6pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
  content((94 * u + 0.3, y + 0.2), anchor: "west", [周期])
  for t in range(0, 100, step: 10) {
    line((t * u, y + 0.2), (t * u, y + 0.05), stroke: 0.6pt + ink)
    content((t * u, y), anchor: "north", text(size: 6.5pt)[#t])
  }
  let lx = 0
  y -= 1.0
  for (c, txt) in ((ink.lighten(35%), [线程 A 取到的指令]), (accent, [线程 B 取到的指令]), (bad, [取到后被作废的指令]), (luma(225), [等待访存数据])) {
    rect((lx, y - 0.2), (lx + 0.4, y + 0.2), fill: c, stroke: none)
    content((lx + 0.55, y), anchor: "west", text(size: 6.5pt, txt))
    lx += 6
  }
})
