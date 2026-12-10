// 处理器是一个转圈的状态机。stage 0 单周期，1 流水线，2 冒险与预测，3 乱序，4 多核，5 SIMD。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "1"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
#let add(p, q) = (p.at(0) + q.at(0), p.at(1) + q.at(1))
#let ring(c, R, names, regs: true, dots: none, pc: true, sc: 1) = {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  // 圆环本身，顺时针
  for k in range(5) {
    let a0 = 90 - 72 * k - 3
    let a1 = 90 - 72 * (k + 1) + 3
    arc(add(c, P(R, a0)), start: a0 * 1deg, stop: a1 * 1deg, radius: R, stroke: 1.6pt + ink,
      mark: if k < 4 or true { m } else { none })
  }
  for (k, n) in names.enumerate() {
    let a = 90 - 72 * k - 36
    content(add(c, P(R + 0.75 * sc, a)), text(size: 9pt * sc, n))
  }
  if pc {
    rect(add(c, (-0.55, R - 0.32)), add(c, (0.55, R + 0.32)), fill: white, stroke: 1.2pt + ink, radius: 0.06)
    content(add(c, (0, R)), text(size: 9pt * sc, weight: "bold")[PC])
  }
  if regs {
    for k in range(1, 5) {
      let a = 90 - 72 * k
      line(add(c, P(R - 0.35, a)), add(c, P(R + 0.35, a)), stroke: 3.2pt + accent)
    }
  }
  if dots != none {
    for (k, lab) in dots {
      let a = 90 - 72 * k - 36
      circle(add(c, P(R, a)), radius: 0.3, fill: accent.lighten(75%), stroke: 1pt + accent)
      content(add(c, P(R, a)), text(size: 7.5pt, fill: accent, weight: "bold", lab))
    }
  }
}
#let names = ([取指], [译码], [执行], [访存], [写回])
#canvas(length: 0.8cm, {
  import draw: *
  let R = 3.0
  if stage == 0 {
    ring((0, 0), R, names, regs: false)
    content((0, 0.25), [一个时钟周期])
    content((0, -0.35), [一条指令走完一整圈])
    content((0, -1.2), text(size: 7.5pt)[圈越长，周期越长])
  } else if stage in (1, 2) {
    let dots = ((0, [i5]), (1, [i4]), (2, [i3]), (3, [i2]), (4, [i1]))
    ring((0, 0), R, names, dots: dots)
    if stage == 1 {
      content((0, 0.3), [流水线寄存器把圈切成五段])
      content((0, -0.3), [每个周期每条指令前进一段])
    } else {
      // 分支要到执行才知道下一个 PC
      let a = P(R - 0.4, -90)
      bezier(a, (0.15, R - 0.45), (1.6, 0.6), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"),
        mark: (end: ">", fill: bad, scale: 0.7))
      content((1.1, 0.15), anchor: "west", text(size: 7pt, fill: bad)[分支要到执行 \ 才知道去向])
      // 预测器：在取指段里当场猜出下一个 PC
      rect((-0.8, R + 1.0), (0.8, R + 1.6), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(88%))
      content((0, R + 1.3), text(size: 7.5pt, fill: accent)[预测器])
      line((0, R + 1.0), (0, R + 0.32), stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
      content((0.95, R + 1.3), anchor: "west", text(size: 7pt, fill: accent)[在取指时就猜出下一个 PC])
      // 数据冒险：执行结果前递给后一条
      bezier(P(R - 0.4, -126), P(R - 0.4, -54), (0, -1.2), stroke: 1.1pt + accent,
        mark: (end: ">", fill: accent, scale: 0.6))
      content((-0.9, -1.05), text(size: 7.5pt, fill: accent)[前递])
    }
  } else if stage == 3 {
    // 乱序：前端按序，中间是一池等待操作数的指令，后端按序提交
    let m = (end: ">", fill: ink, scale: 0.7)
    rect((-5.2, -0.5), (-1.6, 0.5), radius: 0.15, stroke: 1.2pt + ink, fill: luma(240))
    content((-3.4, 0), [取指、译码、重命名])
    content((-3.4, 0.85), text(size: 7.5pt)[按程序顺序])
    rect((-0.9, -1.9), (2.9, 1.9), radius: 0.3, stroke: 1.4pt + accent, fill: accent.lighten(90%))
    content((1.0, 1.55), text(fill: accent, weight: "bold")[指令池])
    let ds = ((-0.3, 0.7, [i3], true), (0.8, 0.9, [i7], false), (2.1, 0.6, [i2], true), (-0.2, -0.4, [i5], false),
              (1.1, -0.2, [i4], true), (2.2, -0.7, [i8], false), (0.6, -1.3, [i6], true))
    for (x, y, l, ready) in ds {
      circle((x, y), radius: 0.3, fill: if ready { accent.lighten(55%) } else { white }, stroke: 1pt + accent)
      content((x, y), text(size: 7.5pt, fill: accent, weight: "bold", l))
    }
    content((1.0, -2.3), text(size: 7.5pt)[操作数齐了就执行（深色），不管先后])
    rect((3.6, -0.5), (7.2, 0.5), radius: 0.15, stroke: 1.2pt + ink, fill: luma(240))
    content((5.4, 0), [重排序缓冲，提交])
    content((5.4, 0.85), text(size: 7.5pt)[按程序顺序])
    line((-1.6, 0), (-0.9, 0), stroke: 1.4pt + ink, mark: m)
    line((2.9, 0), (3.6, 0), stroke: 1.4pt + ink, mark: m)
    line((7.2, 0), (7.7, 0), (7.7, 2.8), (-5.7, 2.8), (-5.7, 0), (-5.2, 0), stroke: 1.4pt + ink, mark: m)
    rect((0.45, 2.5), (1.55, 3.1), fill: white, stroke: 1.2pt + ink, radius: 0.06)
    content((1.0, 2.8), text(weight: "bold")[PC])
  } else if stage == 4 {
    let r = 1.6
    for (i, x) in (-4.4, 0, 4.4).enumerate() {
      ring((x, 0), r, ([], [], [], [], []), regs: true, sc: 0.8)
      content((x, 0), text(size: 8pt)[核 #i])
      line((x, -r - 0.7), (x, -3.2), stroke: 1.2pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.6))
    }
    rect((-6.2, -4.1), (6.2, -3.2), radius: 0.15, stroke: 1.4pt + accent, fill: accent.lighten(90%))
    content((0, -3.65), text(fill: accent)[共享的内存（经过各自的缓存）])
  } else if stage == 5 {
    ring((0, 0), R, ([取指], [译码], [], [访存], [写回]), regs: true)
    // 执行段展开成 8 条车道
    let c = P(R, -90)
    rect(add(c, (-1.8, -1.9)), add(c, (1.8, -0.7)), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(90%))
    for k in range(8) {
      let x = c.at(0) - 1.6 + k * 0.45
      rect((x, c.at(1) - 1.7), (x + 0.3, c.at(1) - 0.9), fill: accent.lighten(50%), stroke: none)
    }
    content(add(c, (0, -2.3)), text(size: 7.5pt, fill: accent)[执行段有八条车道])
    content((0, 0.3), [取指和译码只做一次])
    content((0, -0.3), [执行一次做八份])
  }
})
