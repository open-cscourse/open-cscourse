// 地址空间这条字节带子。stage 0 布局，1 变量与指针，2 堆分配器，3 栈帧，4 垃圾回收。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let mk = (end: ">", fill: ink, scale: 0.7)
#let mka = (end: ">", fill: accent, scale: 0.7)
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 自上而下是高地址到低地址
    let seg(y0, y1, t, fill, sub: none) = {
      rect((0, y0), (5, y1), fill: fill, stroke: 1.2pt + ink)
      content((2.5, (y0 + y1) / 2 + if sub != none { 0.2 } else { 0 }), t)
      if sub != none { content((2.5, (y0 + y1) / 2 - 0.3), text(size: 7.5pt)[#sub]) }
    }
    seg(8, 9.2, [栈], accent.lighten(70%), sub: [自动变量，随调用增减])
    seg(4.2, 8, text(fill: luma(120))[未使用的地址], white)
    seg(2.8, 4.2, [堆], accent.lighten(70%), sub: [malloc 与 free])
    seg(1.4, 2.8, [静态数据], luma(225), sub: [全局变量与常量])
    seg(0, 1.4, [代码], luma(225), sub: [机器指令，只读])
    content((-0.3, 9.2), anchor: "east", text(size: 8pt)[高地址])
    content((-0.3, 0), anchor: "east", text(size: 8pt)[低地址])
    line((5.6, 2.9), (5.6, 4.1), stroke: 1.2pt + accent, mark: mka)
    content((5.8, 3.5), anchor: "west", text(size: 8pt, fill: accent)[向高处增长])
    line((5.6, 8.9), (5.6, 8.1), stroke: 1.2pt + accent, mark: mka)
    content((5.8, 8.5), anchor: "west", text(size: 8pt, fill: accent)[向低处增长])
  } else if stage == 1 {
    // 同一段字节，被读成整数、数组和指针
    let W = 1.6
    let cell(i, n, t, fill: white) = {
      rect((i * W, 0), ((i + n) * W, 1), fill: fill, stroke: 1pt + ink)
      content(((i + n / 2) * W, 0.5), text(size: 8.5pt)[#t])
    }
    cell(0, 1, [42], fill: luma(235))
    for (k, v) in (10, 20, 30, 40).enumerate() { cell(1 + k, 1, [#v], fill: accent.lighten(80%)) }
    cell(5, 2, [0x1004], fill: accent.lighten(55%))
    for (i, a) in ("1000", "1004", "1008", "100c", "1010", "1014").enumerate() {
      content((i * W + 0.1, -0.35), anchor: "west", text(size: 7pt)[#raw("0x" + a)])
    }
    content((0.5 * W, -0.95), text(size: 8pt)[#raw("int x")])
    content((3 * W, -0.95), text(size: 8pt, fill: accent)[#raw("int a[4]")])
    content((6 * W, -0.95), text(size: 8pt)[#raw("int *p")])
    bezier((6 * W - 0.4, 1.0), (1.5 * W, 1.0), (6 * W - 0.4, 3.4), (1.5 * W, 3.4), stroke: 1.2pt + accent, mark: mka)
    content((3.6 * W, 3.0), text(size: 8pt, fill: accent)[#raw("p") 指向 #raw("a[0]")])
    bezier((6 * W + 0.4, 1.0), (2.5 * W, 1.0), (6 * W + 0.4, 2.2), (2.5 * W, 2.2), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"), mark: (end: ">", fill: bad, scale: 0.7))
    content((7.1 * W, 1.9), anchor: "west", text(size: 8pt, fill: bad)[#raw("p + 1") 前进 4 字节 \ 指向 #raw("a[1]")])
    content((4 * W, -1.7), text(size: 8pt)[类型决定读几个字节，也决定指针加一前进多远])
  } else if stage == 2 {
    // 堆：带头部的块，空闲块串成链
    let u = 1.2
    let blk(x, n, used, t) = {
      rect((x * u, 0), ((x + n) * u, 1.2), fill: if used { accent.lighten(70%) } else { white }, stroke: 1.2pt + ink)
      rect((x * u, 0.7), (x * u + 0.5, 1.2), fill: ink.lighten(70%), stroke: 0.8pt + ink)
      content(((x + n / 2) * u + 0.2, 0.4), text(size: 8pt)[#t])
    }
    blk(0, 3, true, [在用 32])
    blk(3, 2, false, [空闲 16])
    blk(5, 4, true, [在用 48])
    blk(9, 2, false, [空闲 16])
    blk(11, 3, false, [空闲 32])
    content((0.25, 1.55), text(size: 7.5pt)[头部])
    line((0.25, 1.4), (0.25, 1.22), stroke: 0.8pt + ink, mark: (end: ">", fill: ink, scale: 0.5))
    content((6 * u, 2.5), text(size: 8pt)[头部记录块的大小和是否在用，所以 free 不需要告诉分配器大小])
    // 空闲链
    bezier((4 * u, -0.1), (10 * u, -0.1), (4 * u, -1.5), (10 * u, -1.5), stroke: 1.2pt + accent, mark: mka)
    bezier((10 * u, -0.1), (12.5 * u, -0.1), (10 * u, -1.0), (12.5 * u, -1.0), stroke: 1.2pt + accent, mark: mka)
    content((7 * u, -1.65), text(size: 8pt, fill: accent)[空闲块串成链，分配时沿链找够大的块])
    line((9 * u, -2.3), (14 * u, -2.3), stroke: 1pt + bad, mark: (start: "|", end: "|", scale: 0.5))
    content((11.5 * u, -2.7), text(size: 8pt, fill: bad)[相邻的空闲块要合并，否则碎成小块])
  } else if stage == 3 {
    // 栈帧：向低地址增长；缓冲区溢出向高地址写
    let fr(y0, y1, t, fill) = {
      rect((0, y0), (5, y1), fill: fill, stroke: 1.2pt + ink)
      content((2.5, (y0 + y1) / 2), t)
    }
    content((2.5, 9.3), text(size: 8pt)[高地址])
    fr(7.8, 9, [main 的栈帧], luma(235))
    fr(6.6, 7.8, [返回地址（回到 main）], bad.lighten(75%))
    fr(5.4, 6.6, [保存的寄存器], accent.lighten(80%))
    fr(3.0, 5.4, [局部数组 #raw("char buf[16]")], accent.lighten(55%))
    fr(1.8, 3.0, [返回地址（回到 f）], luma(235))
    fr(0.6, 1.8, [另一层调用的栈帧], luma(235))
    content((2.5, 0.2), text(size: 8pt)[低地址，栈顶])
    line((5.5, 9), (5.5, 0.6), stroke: 1.2pt + accent, mark: (end: ">", fill: accent, scale: 0.7))
    content((5.7, 4.8), anchor: "west", text(size: 8pt, fill: accent)[每次调用向低地址 \ 压入一个栈帧])
    line((-0.5, 3.4), (-0.5, 6.9), stroke: 1.6pt + bad, mark: (end: ">", fill: bad, scale: 0.8))
    content((-0.7, 5.0), anchor: "east", text(size: 8pt, fill: bad)[越界写向 \ 高地址 \ 改掉返回地址])
  } else if stage == 4 {
    // 可达性：从根出发追指针
    rect((0, 0.6), (2.2, 3.4), fill: luma(235), stroke: 1.2pt + ink)
    content((1.1, 2.0), [根 \ 栈与全局 \ 变量])
    let node(x, y, t, live) = {
      circle((x, y), radius: 0.4, fill: if live { accent.lighten(55%) } else { white }, stroke: if live { 1.2pt + accent } else { (paint: bad, thickness: 1pt, dash: "dashed") })
      content((x, y), text(size: 8pt)[#t])
    }
    let ar(a, b, live) = line(a, b, stroke: if live { 1.1pt + accent } else { 1pt + bad }, mark: (end: ">", fill: if live { accent } else { bad }, scale: 0.6))
    node(4.2, 3.0, "A", true)
    node(4.2, 1.0, "B", true)
    node(6.2, 2.0, "C", true)
    node(8.3, 3.0, "D", true)
    node(6.6, 0.0, "E", false)
    node(8.6, 0.0, "F", false)
    ar((2.2, 2.7), (3.8, 3.0), true)
    ar((2.2, 1.3), (3.8, 1.0), true)
    ar((4.55, 2.8), (5.85, 2.2), true)
    ar((4.55, 1.2), (5.85, 1.8), true)
    ar((6.55, 2.2), (7.95, 2.8), true)
    ar((7.0, 0.0), (8.2, 0.0), false)
    ar((8.2, 0.2), (7.0, 0.2), false)
    content((7.6, -1.0), text(size: 8pt, fill: bad)[E 与 F 互相指向，\ 但从根出发到不了，是垃圾])
    content((6.0, 4.3), text(size: 8pt, fill: accent)[从根出发能到达的对象都还活着])
  }
})
