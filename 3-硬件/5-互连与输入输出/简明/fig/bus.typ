// 互连与输入输出。stage 0 握手，1 共享总线与交叉开关，2 AXI 的五个通道，3 网格上的路由，4 DMA，5 各种互连的带宽。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let arrow = (end: ">", fill: ink, scale: 0.7)
#let aarrow = (end: ">", fill: accent, scale: 0.7)
#let barrow = (end: ">", fill: bad, scale: 0.7)
#let bx(a, b, label, bg: white, st: 1.2pt + ink, size: 8.5pt, fg: ink, weight: "regular") = {
  import draw: *
  rect(a, b, radius: 0.12, fill: bg, stroke: st)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: size, fill: fg, weight: weight, label))
}

#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 握手：valid 与 ready 同时为 1 的那个时钟沿，传送一个数据
    let w = 1.6
    let valid = (1, 1, 1, 0, 1, 1)
    let ready = (0, 1, 1, 1, 0, 1)
    let data = ([D0], [D0], [D1], [], [D2], [D2])
    // 传输发生的列
    for i in range(6) {
      if valid.at(i) == 1 and ready.at(i) == 1 {
        rect((i * w, -0.4), (i * w + w, 6.3), fill: accent.lighten(88%), stroke: none)
        content((i * w + w / 2, 6.6), text(size: 8pt, fill: accent, weight: "bold")[传送])
      }
    }
    let wave(y, vals, name, col) = {
      content((-0.2, y + 0.4), anchor: "east", text(size: 8.5pt, fill: col, weight: "bold", name))
      let pts = ()
      for (i, v) in vals.enumerate() {
        pts.push((i * w, y + v * 0.8))
        pts.push((i * w + w, y + v * 0.8))
      }
      line(..pts, stroke: 1.6pt + col)
      for i in range(1, 6) { if vals.at(i) != vals.at(i - 1) { line((i * w, y), (i * w, y + 0.8), stroke: 1.6pt + col) } }
    }
    for i in range(7) { line((i * w, -0.4), (i * w, 6.0), stroke: (paint: luma(200), thickness: 0.5pt, dash: "dotted")) }
    // 时钟
    content((-0.2, 5.4 + 0.4), anchor: "east", text(size: 8.5pt, weight: "bold")[时钟])
    for i in range(6) { line((i * w, 5.4), (i * w, 6.2), (i * w + w / 2, 6.2), (i * w + w / 2, 5.4), (i * w + w, 5.4), stroke: 1.2pt + ink) }
    wave(3.9, valid, [valid，发送方 \ 有数据], accent)
    wave(2.4, ready, [ready，接收方 \ 能接收], accent)
    content((-0.2, 0.8), anchor: "east", text(size: 8.5pt, weight: "bold")[数据])
    for (i, d) in data.enumerate() {
      if d != [] {
        rect((i * w + 0.05, 0.4), (i * w + w - 0.05, 1.2), fill: white, stroke: 1pt + ink, radius: 0.08)
        content((i * w + w / 2, 0.8), text(size: 8pt, d))
      }
    }
    content((0.5 * w, -0.8), text(size: 7.5pt)[等待：数据 \ 必须保持不变])
    content((3.5 * w, -0.8), text(size: 7.5pt)[无数据])
    content((4.5 * w, -0.8), text(size: 7.5pt)[接收方满])
  } else if stage == 1 {
    // 左：共享总线，右：交叉开关
    content((2.6, 6.4), text(size: 9pt, weight: "bold")[共享总线，同一时刻只有一对在传])
    for (i, y) in (4.8, 3.3, 1.8).enumerate() { bx((0, y - 0.4), (1.6, y + 0.4), [主设备 #i]) ; line((1.6, y), (3.2, y), stroke: 1.1pt + ink) }
    line((3.2, 5.2), (3.2, 0.0), stroke: 3pt + ink)
    bx((0.0, -0.6), (1.6, 0.2), [仲裁器], bg: accent.lighten(85%), st: 1.2pt + accent, fg: accent)
    line((1.6, -0.2), (3.2, -0.2), stroke: 1pt + accent)
    for (i, y) in (3.6, 2.0).enumerate() { line((3.2, y), (4.3, y), stroke: 1.1pt + ink); bx((4.3, y - 0.4), (5.9, y + 0.4), [从设备 #i]) }
    content((2.6, -1.3), text(size: 8pt, fill: bad)[每个主设备平均只有 1/3 的带宽])
    // 交叉开关
    let ox = 9.0
    content((ox + 2.0, 6.4), text(size: 9pt, weight: "bold")[交叉开关，不冲突的几对可以同时传])
    for i in range(3) {
      let y = 4.8 - i * 1.5
      bx((ox - 2.4, y - 0.4), (ox - 0.8, y + 0.4), [主设备 #i])
      line((ox - 0.8, y), (ox + 4.0, y), stroke: 1pt + ink)
    }
    for j in range(3) {
      let x = ox + j * 1.6 + 0.4
      line((x, 5.6), (x, 1.0), stroke: 1pt + ink)
      bx((x - 0.65, 0.2), (x + 0.65, 0.8), [从 #j], size: 7.5pt)
    }
    let paths = ((0, 1), (1, 0), (2, 2))
    for i in range(3) { for j in range(3) {
      let x = ox + j * 1.6 + 0.4
      let y = 4.8 - i * 1.5
      let on = paths.contains((i, j))
      circle((x, y), radius: if on { 0.2 } else { 0.1 }, fill: if on { accent } else { white }, stroke: 1pt + (if on { accent } else { ink }))
    } }
    content((ox + 2.0, -1.3), text(size: 8pt, fill: accent)[代价：交叉点的个数是主设备数乘从设备数])
  } else if stage == 2 {
    // AXI 的五个通道
    bx((0, 0.0), (3.2, 8.0), [主设备], bg: luma(240), size: 10pt, weight: "bold")
    bx((11.0, 0.0), (14.2, 8.0), [从设备], bg: luma(240), size: 10pt, weight: "bold")
    let ch(y, name, desc, fwd) = {
      let a = if fwd { (3.2, y) } else { (11.0, y) }
      let b = if fwd { (11.0, y) } else { (3.2, y) }
      line(a, b, stroke: 1.5pt + accent, mark: aarrow)
      content((7.1, y + 0.4), text(size: 8.5pt, fill: accent, weight: "bold", name))
      content((7.1, y - 0.4), text(size: 7.5pt, desc))
    }
    ch(7.0, [读地址通道 AR], [地址、突发长度], true)
    ch(5.6, [读数据通道 R], [数据与读响应，可以连续很多拍], false)
    ch(3.5, [写地址通道 AW], [地址、突发长度], true)
    ch(2.2, [写数据通道 W], [数据与字节使能], true)
    ch(0.9, [写响应通道 B], [写是否成功], false)
    line((0.2, 4.55), (13.9, 4.55), stroke: (paint: luma(190), thickness: 0.6pt, dash: "dashed"))
    content((7.1, -0.7), text(size: 8pt)[五个通道各有自己的一对 valid 和 ready，各自独立握手])
  } else if stage == 3 {
    // 4×4 网格，维序路由
    let n = 4
    let d = 2.0
    for i in range(n) { for j in range(n) {
      if i + 1 < n { line((i * d, j * d), ((i + 1) * d, j * d), stroke: 1pt + ink) }
      if j + 1 < n { line((i * d, j * d), (i * d, (j + 1) * d), stroke: 1pt + ink) }
    } }
    let route = ((0, 0), (1, 0), (2, 0), (3, 0), (3, 1), (3, 2))
    for k in range(route.len() - 1) {
      let (a, b) = (route.at(k), route.at(k + 1))
      line((a.at(0) * d, a.at(1) * d), (b.at(0) * d, b.at(1) * d), stroke: 2.6pt + accent, mark: if k == route.len() - 2 { aarrow } else { none })
    }
    for i in range(n) { for j in range(n) {
      let on = route.contains((i, j))
      rect((i * d - 0.4, j * d - 0.4), (i * d + 0.4, j * d + 0.4), radius: 0.1, fill: if on { accent.lighten(55%) } else { white }, stroke: 1.2pt + (if on { accent } else { ink }))
    } }
    content((0, -0.9), text(size: 8pt, fill: accent)[出发])
    content((3 * d + 0.9, 2 * d), anchor: "west", text(size: 8pt, fill: accent)[到达])
    content((9.0, 3.0), anchor: "west", text(size: 8pt)[每个方块是一个路由器， \ 连着本地的核和四个邻居])
    content((9.0, 1.4), anchor: "west", text(size: 8pt, fill: accent)[先沿横向走到目标列， \ 再沿纵向走，一共 5 跳])
    content((9.0, -0.1), anchor: "west", text(size: 8pt)[4×4 网格的直径是 6 跳， \ 二分带宽是 4 条链路])
  } else if stage == 4 {
    // DMA：描述符、搬运、中断
    bx((0, 0), (3.4, 1.4), [处理器], bg: luma(240), size: 10pt, weight: "bold")
    bx((5.3, 4.0), (9.1, 5.4), [内存], bg: luma(240), size: 10pt, weight: "bold")
    bx((10.6, 0), (14.8, 1.4), [设备，带 DMA 引擎], bg: accent.lighten(85%), st: 1.4pt + accent, fg: accent, size: 8.5pt, weight: "bold")
    let step(p, n, col) = { circle(p, radius: 0.3, fill: white, stroke: 1.3pt + col); content(p, text(size: 8pt, fill: col, weight: "bold", [#n])) }
    line((1.7, 1.4), (5.3, 4.5), stroke: 1.3pt + ink, mark: arrow)
    step((3.5, 2.95), 1, ink)
    content((3.0, 3.9), anchor: "east", text(size: 8pt)[在内存里准备描述符： \ 数据放在哪里，有多长])
    line((3.4, 0.5), (11.0, 0.5), stroke: 1.3pt + ink, mark: arrow)
    step((7.2, 0.5), 2, ink)
    content((7.2, 1.0), text(size: 8pt)[写设备的寄存器，启动])
    line((12.0, 1.4), (9.1, 4.5), stroke: 1.5pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.7))
    step((10.6, 3.0), 3, accent)
    content((14.5, 3.4), anchor: "east", text(size: 8pt, fill: accent)[设备自己读描述符， \ 并读写内存里的数据])
    bezier((12.7, 0), (1.7, 0), (12.0, -2.8), (2.4, -2.8), stroke: 1.3pt + bad, mark: barrow)
    step((7.2, -2.1), 4, bad)
    content((7.2, -3.0), text(size: 8pt, fill: bad)[传完了，向处理器发一个中断])
  } else if stage == 5 {
    // 各种互连的单向带宽（GB/s），对数坐标
    let items = (
      ([千兆以太网], 0.125, ink.lighten(55%)),
      ([SATA 3], 0.6, ink.lighten(55%)),
      ([PCIe 4.0 ×4，一块固态硬盘], 7.9, accent.lighten(45%)),
      ([100 Gb 以太网], 12.5, ink.lighten(55%)),
      ([一个 DDR4-3200 通道], 25.6, accent.lighten(45%)),
      ([PCIe 4.0 ×16], 31.5, accent.lighten(45%)),
      ([PCIe 5.0 ×16], 63, accent.lighten(45%)),
      ([一个 HBM3 堆栈], 819, accent),
    )
    let L(v) = (calc.log(v, base: 10) + 1.3) * 1.9
    for (i, (n, v, c)) in items.enumerate() {
      let y = 7.0 - i * 0.95
      content((-0.2, y), anchor: "east", text(size: 8.5pt, n))
      rect((0, y - 0.3), (L(v), y + 0.3), fill: c, stroke: none)
      content((L(v) + 0.2, y), anchor: "west", text(size: 8.5pt, [#v GB/s]))
    }
    line((0, 7.6), (0, -0.4), stroke: 0.8pt + ink)
    content((0, -0.9), anchor: "west", text(size: 7.5pt)[横条的长度按对数画，PCIe 为一个方向的带宽])
  }
})
