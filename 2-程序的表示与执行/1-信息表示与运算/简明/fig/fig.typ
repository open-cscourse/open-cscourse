// 有限的比特。stage 0 补码环，1 环上的加法，2 内存中的字节，3 浮点数轴，4 浮点格式的位分配。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
// 4 位环：模式 k 放在从正上方起顺时针第 k 格
#let ang(k) = 90 - 22.5 * k
#let sgn(k) = if k < 8 { k } else { k - 16 }
#canvas(length: 0.8cm, {
  import draw: *
  if stage in (0, 1) {
    let R = 3.4
    circle((0, 0), radius: R, stroke: 1.4pt + ink)
    for k in range(16) {
      let a = ang(k)
      let neg = k >= 8
      circle(P(R, a), radius: 0.2, fill: if neg { accent.lighten(70%) } else { white }, stroke: 1pt + ink)
      content(P(R + 0.75, a), text(size: 8.5pt)[#k])
      content(P(R - 0.8, a), text(size: 8.5pt, fill: accent, weight: "bold")[#sgn(k)])
    }
    content((0, 0.9), text(size: 8pt)[外圈是无符号读法])
    content((0, 0.35), text(size: 8pt, fill: accent)[内圈是补码读法])
    content((0, -0.2), text(size: 8pt)[十六个模式首尾相接])
    if stage == 1 {
      // 6 + 3：顺时针走三格，越过 7 与 8 之间的界线
      arc((0, 0), start: ang(6) * 1deg, stop: ang(9) * 1deg, radius: R + 1.55, anchor: "origin",
        stroke: 1.6pt + bad, mark: (end: ">", fill: bad, scale: 0.8))
      line(P(R - 0.4, ang(7.5)), P(R + 1.2, ang(7.5)), stroke: (paint: bad, thickness: 1pt, dash: "dashed"))
      content((0, -6.6), text(size: 8pt, fill: bad)[6 加 3 顺时针走三格])
      content((0, -7.2), text(size: 8pt, fill: bad)[无符号得 9，补码得 −7])
      content((0, -7.8), text(size: 8pt, fill: bad)[补码读法在虚线处越界])
    }
  } else if stage == 2 {
    // 0x12345678 的字节序，以及结构体的对齐
    let cell(x, y, t, fill: white, w: 1.1) = {
      rect((x, y), (x + w, y + 0.8), fill: fill, stroke: 1pt + ink)
      content((x + w / 2, y + 0.4), text(size: 8.5pt)[#t])
    }
    content((-1.2, 2.6), anchor: "east", text(size: 8pt)[地址])
    for i in range(4) { content((i * 1.1 + 0.55, 2.6), text(size: 8pt)[#raw("+" + str(i))]) }
    content((-1.2, 1.6), anchor: "east", [小端])
    for (i, b) in ("78", "56", "34", "12").enumerate() { cell(i * 1.1, 1.2, raw(b), fill: accent.lighten(80%)) }
    content((-1.2, 0.4), anchor: "east", [大端])
    for (i, b) in ("12", "34", "56", "78").enumerate() { cell(i * 1.1, 0, raw(b), fill: luma(235)) }
    content((2.2, -0.7), text(size: 8pt)[整数 0x12345678 的四个字节])
    // 结构体
    let y0 = -2.6
    content((-1.2, y0 + 0.4), anchor: "east", text(size: 8pt)[#raw("char, int, char")])
    for i in range(12) {
      let used = i == 0 or (i >= 4 and i < 8) or i == 8
      cell(i * 0.62, y0, "", fill: if used { accent.lighten(55%) } else { luma(235) }, w: 0.62)
    }
    content((6.2, y0 - 0.5), text(size: 8pt)[共 12 字节，深色是有用的数据，浅色是填充])
    let y1 = -4.6
    content((-1.2, y1 + 0.4), anchor: "east", text(size: 8pt)[#raw("int, char, char")])
    for i in range(8) {
      let used = i < 6
      cell(i * 0.62, y1, "", fill: if used { accent.lighten(55%) } else { luma(235) }, w: 0.62)
    }
    content((4.0, y1 - 0.5), text(size: 8pt)[调整成员的顺序后只有 8 字节])
  } else if stage == 3 {
    // 玩具浮点：3 位尾数。每一档 [2^e, 2^(e+1)) 里有 8 个等间距的数
    let sc = 1.15
    let pos(v) = (v - 1) * sc
    let y = 0
    line((-0.4, y), (8 * sc + 0.2, y), stroke: 1.2pt + ink, mark: (end: ">", fill: ink, scale: 0.7))
    let step = 1.0
    let v = 1.0
    let e = 0
    for e in range(3) {
      let h = calc.pow(2, e)
      for j in range(8) {
        let x = h * (1 + j / 8)
        line((pos(x), y - 0.25), (pos(x), y + 0.25), stroke: 1pt + if j == 0 { accent } else { ink })
      }
    }
    for (x, t) in ((1, "1"), (2, "2"), (4, "4"), (8, "8")) {
      line((pos(x), y - 0.45), (pos(x), y + 0.45), stroke: 1.6pt + accent)
      content((pos(x), y - 0.9), text(fill: accent, weight: "bold")[#t])
    }
    for (a, b, t) in ((1, 2, "间距 1/8"), (2, 4, "间距 1/4"), (4, 8, "间距 1/2")) {
      content(((pos(a) + pos(b)) / 2, y + 1.0), text(size: 8pt)[#t])
      line((pos(a) + 0.05, y + 0.65), (pos(b) - 0.05, y + 0.65), stroke: 0.8pt + accent,
        mark: (start: "|", end: "|", scale: 0.5))
    }
    content((3.5, y - 1.8), text(size: 8pt)[每一档都有八个数，档越高，数之间隔得越远])
  } else if stage == 4 {
    let fmts = (
      ("FP32", 1, 8, 23), ("FP16", 1, 5, 10), ("BF16", 1, 8, 7),
      ("FP8 E4M3", 1, 4, 3), ("FP8 E5M2", 1, 5, 2),
    )
    let u = 0.2
    for (i, (n, s, e, m)) in fmts.enumerate() {
      let y = -i * 1.1
      content((-0.2, y + 0.4), anchor: "east", text(size: 8.5pt)[#n])
      let x = 0
      for (w, c) in ((s, bad), (e, accent), (m, ink)) {
        rect((x * u, y), ((x + w) * u, y + 0.8), fill: c.lighten(if c == ink { 80% } else { 60% }), stroke: 0.8pt + c)
        x += w
      }
      content((33 * u, y + 0.4), anchor: "west", text(size: 8pt)[#raw(str(e) + " 位指数，" + str(m) + " 位尾数")])
    }
    let y = -5.5
    rect((0, y), (0.4, y + 0.4), fill: bad.lighten(60%), stroke: 0.8pt + bad)
    content((0.6, y + 0.2), anchor: "west", text(size: 8pt)[符号])
    rect((2, y), (2.4, y + 0.4), fill: accent.lighten(60%), stroke: 0.8pt + accent)
    content((2.6, y + 0.2), anchor: "west", text(size: 8pt)[指数])
    rect((4, y), (4.4, y + 0.4), fill: ink.lighten(80%), stroke: 0.8pt + ink)
    content((4.6, y + 0.2), anchor: "west", text(size: 8pt)[尾数])
  }
})
