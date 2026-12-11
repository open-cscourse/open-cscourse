// 数字逻辑：开关、组合逻辑的云、加法器的级数、转圈的状态与组合逻辑、周期的构成、状态机。
// stage 0 与非门的开关模型，1 组合逻辑与关键路径，2 两种加法器的级数，3 状态加组合逻辑的圈，4 一个周期的构成，5 状态机。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let arrow = (end: ">", fill: ink, scale: 0.7)
#let aarrow = (end: ">", fill: accent, scale: 0.7)

// 与非门的两个开关网络：a、b 是输入的值
#let nand-panel(ox, a, b) = {
  import draw: *
  let sw(x, y, name, closed) = {
    rect((ox + x - 0.45, y - 0.35), (ox + x + 0.45, y + 0.35), radius: 0.08,
      fill: if closed { accent.lighten(55%) } else { white }, stroke: 1.1pt + (if closed { accent } else { ink }))
    content((ox + x, y), text(size: 8pt, weight: "bold", name))
  }
  let up_a = a == 0
  let up_b = b == 0
  let down = a == 1 and b == 1
  let w = 1pt + ink
  let h = 2.2pt + accent
  // 电源与地
  line((ox - 1.8, 5.2), (ox + 1.8, 5.2), stroke: 1.6pt + ink)
  content((ox - 1.8, 5.2), anchor: "east", padding: 0.15, text(size: 8pt)[电源（1）])
  line((ox - 0.8, -2.0), (ox + 0.8, -2.0), stroke: 1.6pt + ink)
  content((ox - 0.8, -2.0), anchor: "east", padding: 0.15, text(size: 8pt)[地（0）])
  // 上拉：两个并联的开关，输入为 0 时闭合
  for (x, up) in ((-1.0, up_a), (1.0, up_b)) {
    line((ox + x, 5.2), (ox + x, 4.35), stroke: if up { h } else { w })
    line((ox + x, 3.65), (ox + x, 2.6), stroke: if up { h } else { w })
  }
  line((ox - 1.0, 2.6), (ox + 1.0, 2.6), stroke: w)
  if up_a { line((ox - 1.0, 2.6), (ox, 2.6), stroke: h) }
  if up_b { line((ox + 1.0, 2.6), (ox, 2.6), stroke: h) }
  sw(-1.0, 4.0, [A], up_a)
  sw(1.0, 4.0, [B], up_b)
  // 输出
  line((ox, 2.6), (ox, 1.9), stroke: if up_a or up_b { h } else { w })
  line((ox, 1.9), (ox, 1.2), stroke: if down { h } else { w })
  line((ox, 1.9), (ox + 1.9, 1.9), stroke: w)
  circle((ox, 1.9), radius: 0.07, fill: ink, stroke: none)
  content((ox + 2.05, 1.9), anchor: "west", text(weight: "bold")[Y = #(if down { 0 } else { 1 })])
  // 下拉：两个串联的开关，输入为 1 时闭合
  sw(0, 0.85, [A], a == 1)
  line((ox, 0.5), (ox, 0.1), stroke: if down { h } else { w })
  sw(0, -0.25, [B], b == 1)
  line((ox, -0.6), (ox, -2.0), stroke: if down { h } else { w })
  content((ox, 5.9), text(size: 9pt)[A = #a，B = #b])
}

#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    nand-panel(0, 1, 1)
    nand-panel(7.2, 0, 1)
    content((0, -2.8), text(size: 8pt, fill: accent)[下面的开关通，输出接到地])
    content((7.2, -2.8), text(size: 8pt, fill: accent)[上面有开关通，输出接到电源])
    content((3.6, -3.6), text(size: 8pt)[上面两个开关输入为 0 时闭合，下面两个输入为 1 时闭合，总有一边通、一边断])
  } else if stage == 1 {
    // 组合逻辑的云：输入从左边进入，逐级经过门，最长的一条路径决定输出何时稳定
    rect((-0.2, -3.0), (9.6, 3.0), radius: 0.9, stroke: 1.4pt + ink, fill: luma(245))
    let cols = (1.4, 3.6, 5.8, 8.0)
    let nodes = (
      ((cols.at(0), 1.8), (cols.at(0), 0), (cols.at(0), -1.8)),
      ((cols.at(1), 1.3), (cols.at(1), -0.6), (cols.at(1), -2.0)),
      ((cols.at(2), 1.8), (cols.at(2), 0.3), (cols.at(2), -1.6)),
      ((cols.at(3), 0.9), (cols.at(3), -0.9)),
    )
    let edges = ((0, 0, 1, 0), (0, 1, 1, 0), (0, 1, 1, 1), (0, 2, 1, 1), (0, 2, 1, 2), (1, 0, 2, 0), (1, 0, 2, 1), (1, 1, 2, 1), (1, 2, 2, 2),
      (1, 1, 2, 2), (2, 0, 3, 0), (2, 1, 3, 0), (2, 1, 3, 1), (2, 2, 3, 1))
    let crit = ((0, 1), (1, 1), (2, 1), (3, 0))
    let on(a, b) = { let p = (a, b); crit.contains((a, b)) }
    for (c0, i0, c1, i1) in edges {
      let hot = crit.contains((c0, i0)) and crit.contains((c1, i1))
      line(nodes.at(c0).at(i0), nodes.at(c1).at(i1), stroke: if hot { 2.4pt + accent } else { 0.9pt + ink })
    }
    for (ci, col) in nodes.enumerate() {
      for (ni, p) in col.enumerate() {
        circle(p, radius: 0.32, fill: if crit.contains((ci, ni)) { accent.lighten(55%) } else { white },
          stroke: 1.1pt + (if crit.contains((ci, ni)) { accent } else { ink }))
      }
    }
    for y in (1.8, 0, -1.8) { line((-1.4, y), (cols.at(0) - 0.32, y), stroke: 1pt + ink, mark: arrow) }
    for y in (0.9, -0.9) { line((cols.at(3) + 0.32, y), (10.8, y), stroke: 1pt + ink, mark: arrow) }
    content((-1.5, 2.6), anchor: "west", text(size: 8pt)[输入])
    content((10.9, 1.7), anchor: "east", text(size: 8pt)[输出])
    content((4.7, -3.5), text(size: 8pt, fill: accent)[最长的一条路径经过四级门，它决定输出何时才能稳定])
  } else if stage == 2 {
    // 两种加法器最长路径上的门数
    let ws = (4, 8, 16, 32, 64)
    let rip = (12, 20, 36, 68, 132)
    let la = (8, 12, 12, 16, 16)
    let sc = 3.6 / 132
    line((0, 0), (0, 3.9), stroke: 1pt + ink)
    line((0, 0), (11.0, 0), stroke: 1pt + ink)
    for v in (0, 50, 100) {
      line((-0.12, v * sc * 1.0 * 1.0), (0, v * sc), stroke: 1pt + ink)
      content((-0.2, v * sc), anchor: "east", text(size: 7.5pt)[#v])
    }
    for (i, w) in ws.enumerate() {
      let x0 = 0.5 + i * 2.1
      rect((x0, 0), (x0 + 0.8, rip.at(i) * sc), fill: ink.lighten(45%), stroke: none)
      rect((x0 + 0.85, 0), (x0 + 1.65, la.at(i) * sc), fill: accent, stroke: none)
      content((x0 + 0.4, rip.at(i) * sc + 0.25), text(size: 7.5pt)[#rip.at(i)])
      content((x0 + 1.25, la.at(i) * sc + 0.25), text(size: 7.5pt, fill: accent)[#la.at(i)])
      content((x0 + 0.83, -0.4), text(size: 8pt)[#w 位])
    }
    content((0, 4.4), anchor: "west", text(size: 8pt)[最长路径上的门数])
    rect((0.6, 3.55), (1.0, 3.9), fill: ink.lighten(45%), stroke: none)
    content((1.1, 3.72), anchor: "west", text(size: 8pt)[行波进位])
    rect((3.2, 3.55), (3.6, 3.9), fill: accent, stroke: none)
    content((3.7, 3.72), anchor: "west", text(size: 8pt, fill: accent)[先行进位])
  } else if stage == 3 {
    // 状态加组合逻辑：一个圈
    let m = arrow
    rect((-6, -1), (-2, 1), radius: 0.15, stroke: 1.6pt + accent, fill: accent.lighten(88%))
    content((-4, 0.35), text(weight: "bold", fill: accent)[状态寄存器])
    content((-4, -0.35), text(size: 8pt, fill: accent)[记住当前状态])
    line((-5.5, -1), (-5.2, -0.65), (-4.9, -1), stroke: 1pt + accent)
    rect((2, -1.4), (7.4, 1.4), radius: 0.7, stroke: 1.6pt + ink, fill: luma(245))
    content((4.7, 0.4), text(weight: "bold")[组合逻辑])
    content((4.7, -0.4), text(size: 8pt)[由当前状态和输入算出结果])
    line((-2, 0.4), (2, 0.4), stroke: 1.4pt + ink, mark: m)
    content((0, 0.8), text(size: 8pt)[当前状态])
    line((4.7, 1.4), (4.7, 3.0), (-4, 3.0), (-4, 1), stroke: 1.4pt + ink, mark: m)
    content((0.3, 3.4), text(size: 8pt)[下一个状态，在时钟沿到来时才写进去])
    line((9, -0.7), (7.4, -0.7), stroke: 1.2pt + ink, mark: m)
    content((9.1, -0.7), anchor: "west", text(size: 8pt)[输入])
    line((7.4, 0.7), (9, 0.7), stroke: 1.2pt + ink, mark: m)
    content((9.1, 0.7), anchor: "west", text(size: 8pt)[输出])
    // 时钟
    line((-4, -3.2), (-4, -1), stroke: 1.1pt + accent, mark: aarrow)
    content((-4, -3.55), text(size: 8pt, fill: accent)[时钟：每个周期一次])
  } else if stage == 4 {
    // 一个周期的构成：以单周期处理器为例
    let X(t) = t * 0.0105
    let segs = ((0, 100, [PC 的输出变化], ink.lighten(55%)), (100, 900, [最长路径：取指、读寄存器、ALU、访存、写回，共 800 ps], accent.lighten(35%)),
      (900, 925, [], bad.lighten(30%)))
    // 时钟波形
    let y = 3.0
    line((-0.5, y), (0, y), (0, y + 0.8), (X(925) / 2, y + 0.8), (X(925) / 2, y), (X(925), y), (X(925), y + 0.8), (X(925) + 0.7, y + 0.8), stroke: 1.2pt + ink)
    content((-0.7, y + 0.4), anchor: "east", text(size: 8pt)[时钟])
    line((0, y - 0.2), (0, 1.6), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"))
    line((X(925), y - 0.2), (X(925), 1.6), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"))
    for (a, b, lab, col) in segs {
      rect((X(a), 0.4), (X(b), 1.4), fill: col, stroke: 0.8pt + ink)
    }
    content((X(50) + 0.4, 1.9), text(size: 8pt)[100 ps])
    content((X(500), 0.9), text(size: 8pt)[800 ps])
    content((X(500), 1.9), text(size: 8pt)[组合逻辑的最长路径])
    content((X(912) - 0.4, 1.9), text(size: 8pt, fill: bad)[25 ps])
    line((X(0), 0.2), (X(925), 0.2), stroke: 1pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
    content((X(462), -0.25), text(size: 8pt)[一个时钟周期 925 ps，约 1.08 GHz])
    content((X(50), -0.9), anchor: "north", text(size: 8pt)[时钟沿之后，寄存器 \ 的输出才开始变化])
    content((X(912), -0.9), anchor: "north", text(size: 8pt, fill: bad)[下一个时钟沿之前 \ 数据要提前稳定])
  } else if stage == 5 {
    // 状态机：串口接收器，状态转成一个圈
    let R = 3.2
    let names = ([空闲], [起始位], [数据位 \ 共 8 位], [停止位])
    let ang = (90, 0, -90, 180)
    let hint = ([一直等待线路上\ 出现 0], [在位的中央采样 \ 确认起始位], [每个周期收一位，\ 数完 8 位], [线路应当为 1，\ 帧结束])
    for k in range(4) {
      let a0 = ang.at(k) - 90 * 0 
      let c1 = (R * calc.cos(ang.at(k) * 1deg), R * calc.sin(ang.at(k) * 1deg))
      let kn = calc.rem(k + 1, 4)
      let c2 = (R * calc.cos(ang.at(kn) * 1deg), R * calc.sin(ang.at(kn) * 1deg))
      let s = ang.at(k) - 22
      let e = ang.at(k) - 90 + 22
      arc((R * calc.cos(s * 1deg), R * calc.sin(s * 1deg)), start: s * 1deg, stop: e * 1deg, radius: R, stroke: 1.6pt + ink, mark: arrow)
    }
    for k in range(4) {
      let c1 = (R * calc.cos(ang.at(k) * 1deg), R * calc.sin(ang.at(k) * 1deg))
      circle(c1, radius: 0.95, fill: if k == 2 { accent.lighten(80%) } else { white }, stroke: 1.5pt + accent)
      content(c1, text(size: 8.5pt, weight: "bold", fill: accent, names.at(k)))
    }
    let lab = ((45, [线路出现 0], "west"), (-45, [起始位确认无误], "west"), (-135, [收满 8 位], "east"), (135, [线路为 1], "east"))
    for (a, t, an) in lab {
      content((3.35 * calc.cos(a * 1deg), 3.35 * calc.sin(a * 1deg)), anchor: an, text(size: 7.5pt, fill: accent, t))
    }
    content((0, 0.55), text(size: 8.5pt)[状态寄存器里只有几位：])
    content((0, 0.0), text(size: 8.5pt)[当前处于哪个阶段，])
    content((0, -0.55), text(size: 8.5pt)[已经收到了几位数据])
  } else if stage == 6 {
    // SR 锁存器：两个或非门交叉相连
    let g(x, y, n) = {
      rect((x - 1.0, y - 0.6), (x + 1.0, y + 0.6), radius: 0.3, stroke: 1.5pt + ink, fill: luma(245))
      content((x, y), text(weight: "bold")[或非])
    }
    g(0, 1.6, "a")
    g(0, -1.6, "b")
    // 输入
    line((-3.2, 1.9), (-1.0, 1.9), stroke: 1.1pt + ink, mark: arrow)
    content((-3.3, 1.9), anchor: "east", text(size: 8pt)[清 0 的输入 R])
    line((-3.2, -1.9), (-1.0, -1.9), stroke: 1.1pt + ink, mark: arrow)
    content((-3.3, -1.9), anchor: "east", text(size: 8pt)[置 1 的输入 S])
    // 输出与交叉反馈
    line((1.0, 1.6), (3.2, 1.6), stroke: 1.4pt + accent, mark: aarrow)
    content((3.3, 1.6), anchor: "west", text(fill: accent, weight: "bold")[Q])
    line((1.0, -1.6), (3.2, -1.6), stroke: 1.4pt + accent, mark: aarrow)
    content((3.3, -1.6), anchor: "west", text(fill: accent)[Q 的反相])
    line((2.0, 1.6), (2.0, 0.4), (-1.6, -0.4), (-1.6, -1.3), (-1.0, -1.3), stroke: 1.2pt + accent, mark: aarrow)
    line((2.0, -1.6), (2.0, -0.4), (-1.6, 0.4), (-1.6, 1.3), (-1.0, 1.3), stroke: 1.2pt + accent, mark: aarrow)
    content((0, -3.2), text(size: 8pt, fill: accent)[蓝色的反馈线让输出停在 0 或 1，自己把自己保持住])
  }
})
