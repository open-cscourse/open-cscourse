// GPU 是把处理器的圈改成吞吐的形状。stage 0 一个 SM，1 线程束轮流掩盖延迟，2 分支发散，
// 3 网格、线程块与整颗芯片，4 合并访存，5 共享内存分块。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let am(c) = (end: ">", fill: c, scale: 0.7)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
#let add(p, q) = (p.at(0) + q.at(0), p.at(1) + q.at(1))
// 与 3.2 节相同的圈：五段，顺时针，段间有流水线寄存器
#let ring(c, R, names, sc: 1, pc: true, lw: 1.6pt) = {
  import draw: *
  for k in range(5) {
    let a0 = 90 - 72 * k - 3
    let a1 = 90 - 72 * (k + 1) + 3
    arc(add(c, P(R, a0)), start: a0 * 1deg, stop: a1 * 1deg, radius: R, stroke: lw + ink,
      mark: (end: ">", fill: ink, scale: 0.7 * sc))
  }
  for (k, n) in names.enumerate() {
    let a = 90 - 72 * k - 36
    content(add(c, P(R + 0.75 * sc, a)), text(size: 9pt * sc, n))
  }
  for k in range(1, 5) {
    let a = 90 - 72 * k
    line(add(c, P(R - 0.35 * sc, a)), add(c, P(R + 0.35 * sc, a)), stroke: 3.2pt * sc + accent)
  }
  if pc {
    rect(add(c, (-0.55 * sc, R - 0.32 * sc)), add(c, (0.55 * sc, R + 0.32 * sc)), fill: white, stroke: 1.2pt + ink, radius: 0.06)
    content(add(c, (0, R)), text(size: 9pt * sc, weight: "bold")[PC])
  }
}
#let cell(a, b, fill: white, st: 1pt + ink) = draw.rect(a, b, fill: fill, stroke: st)
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    let R = 3.0
    ring((0, 0), R, ([取指], [译码], [], [访存], [写回]))
    // 执行段展开成很多条车道
    let c = P(R, -90)
    rect(add(c, (-2.3, -1.9)), add(c, (2.3, -0.7)), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(90%))
    for k in range(16) {
      let x = c.at(0) - 2.15 + k * 0.27
      rect((x, c.at(1) - 1.7), (x + 0.18, c.at(1) - 0.9), fill: accent.lighten(45%), stroke: none)
    }
    content(add(c, (0, -2.35)), text(size: 8pt, fill: accent)[一条指令同时在 32 个线程上执行])
    content((0, 0.35), [没有乱序的指令池])
    content((0, -0.3), [没有复杂的分支预测])
    // 左边：驻留在 SM 上的线程束，各有自己的 PC 和寄存器
    let ox = -9.6
    content((ox + 1.9, 4.0), text(weight: "bold")[驻留的线程束])
    let ws = ((0, true), (1, false), (2, false), (3, true), (4, false), (5, false))
    for (i, (w, ready)) in ws.enumerate() {
      let y = 3.0 - i * 0.85
      rect((ox, y - 0.32), (ox + 3.8, y + 0.32), radius: 0.08, fill: if ready { accent.lighten(70%) } else { white },
        stroke: 1pt + (if ready { accent } else { ink }))
      content((ox + 0.15, y), anchor: "west", text(size: 7.5pt)[线程束 #w：PC 与寄存器])
      if not ready { content((ox + 3.95, y), anchor: "west", text(size: 7pt, fill: bad)[等内存]) }
    }
    content((ox + 1.9, -2.2), text(size: 10pt)[⋮])
    content((ox + 1.9, -2.9), text(size: 7.5pt)[每个 SM 最多 64 个])
    // 调度器挑一个就绪的线程束
    bezier((ox + 3.8, 3.0), (-0.6, R), (-3.0, 4.6), stroke: 1.3pt + accent, mark: am(accent))
    content((-4.4, 4.7), anchor: "south", text(size: 8pt, fill: accent)[每个周期挑一个就绪的线程束])
  } else if stage == 1 {
    // 四个线程束轮流：每个算 2 个单位，然后等内存 6 个单位
    let u = 0.42
    let cols = (accent, accent.lighten(25%), accent.lighten(45%), accent.lighten(62%))
    for w in range(4) {
      let y = 3.0 - w * 0.8
      content((-0.3, y + 0.25), anchor: "east", text(size: 8pt)[线程束 #w])
      for k in range(4) {
        let s = w * 2 + k * 8
        if s < 30 {
          rect((s * u, y), ((s + 2) * u, y + 0.5), fill: cols.at(w), stroke: 0.6pt + white)
          let e = calc.min(s + 8, 30)
          if s + 2 < 30 {
            line(((s + 2) * u + 0.05, y + 0.25), (e * u - 0.05, y + 0.25), stroke: (paint: bad, thickness: 0.9pt, dash: "dotted"))
          }
        }
      }
    }
    content((2 * u + 1.0, 3.75), anchor: "west", text(size: 7.5pt, fill: bad)[虚线是等内存的时间])
    // 运算部件的占用
    content((-0.3, -0.45), anchor: "east", text(size: 8pt, weight: "bold")[运算部件])
    for s in range(0, 30, step: 2) {
      let w = calc.rem(int(s / 2), 4)
      rect((s * u, -0.7), ((s + 2) * u, -0.2), fill: cols.at(w), stroke: 0.6pt + white)
    }
    line((0, -1.1), (30 * u + 0.3, -1.1), stroke: 0.8pt + ink, mark: am(ink))
    content((30 * u + 0.4, -1.1), anchor: "west", text(size: 8pt)[时间])
    content((15 * u, -1.6), text(size: 8pt, fill: accent)[四个线程束轮流，运算部件一直有活干；只有线程束 0 时，四分之三的时间空着])
  } else if stage == 2 {
    // 8 个线程（代表一个线程束的 32 个）执行 if (x < 0) y = -x; else y = x;
    let xs = (-3, 5, -1, -7, 2, 4, -6, 8)
    let rows = (([计算条件 x < 0], i => true), ([y = -x], i => xs.at(i) < 0), ([y = x], i => xs.at(i) >= 0), ([汇合之后], i => true))
    let w = 1.0
    for i in range(8) {
      content((i * w + w / 2, 0.9), text(size: 7.5pt)[#i])
      content((i * w + w / 2, 0.4), text(size: 7pt)[x = #xs.at(i)])
    }
    content((-0.3, 0.9), anchor: "east", text(size: 8pt)[线程])
    for (r, (lab, on)) in rows.enumerate() {
      let y = -0.4 - r * 0.85
      content((-0.3, y + 0.3), anchor: "east", text(size: 8pt, lab))
      for i in range(8) {
        let act = on(i)
        rect((i * w + 0.04, y), ((i + 1) * w - 0.04, y + 0.6), radius: 0.05,
          fill: if act { accent.lighten(40%) } else { luma(230) }, stroke: if act { none } else { 0.6pt + luma(190) })
      }
    }
    content((8 * w + 0.3, -0.95), anchor: "west", text(size: 8pt, fill: bad)[两条路径先后执行，])
    content((8 * w + 0.3, -1.5), anchor: "west", text(size: 8pt, fill: bad)[每次只有一部分车道在干活])
    content((8 * w + 0.3, -2.8), anchor: "west", text(size: 8pt)[灰色是被掩码关掉的车道])
  } else if stage == 3 {
    // 左：网格由线程块组成。右：芯片由很多个 SM、L2 和显存组成
    content((1.75, 3.2), text(weight: "bold")[网格])
    for i in range(4) {
      for j in range(3) {
        let x = i * 0.9
        let y = 2.2 - j * 0.9
        rect((x, y), (x + 0.75, y + 0.75), radius: 0.06, fill: accent.lighten(80%), stroke: 1pt + accent)
        for a in range(3) { for b in range(3) {
          circle((x + 0.17 + a * 0.2, y + 0.17 + b * 0.2), radius: 0.05, fill: accent, stroke: none)
        } }
      }
    }
    content((1.75, -0.6), text(size: 7.5pt)[每个方块是一个线程块，])
    content((1.75, -1.1), text(size: 7.5pt)[内有几十到上千个线程])
    let ox = 6.2
    rect((ox - 0.3, -3.5), (ox + 9.3, 3.9), radius: 0.2, stroke: 1.2pt + ink, fill: luma(250))
    content((ox + 4.5, 3.5), text(weight: "bold")[GPU 芯片（H100 有 132 个 SM）])
    for i in range(4) {
      for j in range(2) {
        let c = (ox + 1.1 + i * 2.25, 2.1 - j * 2.3)
        ring(c, 0.62, ([], [], [], [], []), sc: 0.45, pc: false, lw: 1.1pt)
        content(c, text(size: 7pt)[SM])
        rect((c.at(0) - 0.85, c.at(1) - 1.35), (c.at(0) + 0.85, c.at(1) - 0.95), fill: accent.lighten(75%), stroke: 0.6pt + accent)
        content((c.at(0), c.at(1) - 1.15), text(size: 6pt, fill: accent)[共享内存])
      }
    }
    rect((ox, -2.55), (ox + 9.0, -2.0), radius: 0.06, fill: luma(225), stroke: 0.8pt + ink)
    content((ox + 4.5, -2.27), text(size: 7.5pt)[L2 缓存，50 MB])
    rect((ox, -3.3), (ox + 9.0, -2.75), radius: 0.06, fill: luma(200), stroke: 0.8pt + ink)
    content((ox + 4.5, -3.02), text(size: 7.5pt)[HBM 显存，80 GB，3.35 TB/s])
    // 线程块分配给 SM
    bezier((3.6, 2.6), (ox + 0.4, 2.4), (5.0, 3.1), stroke: 1.2pt + accent, mark: am(accent))
    bezier((3.6, 0.8), (ox + 0.4, 0.1), (5.0, 0.2), stroke: 1.2pt + accent, mark: am(accent))
    content((1.75, -2.0), text(size: 7.5pt, fill: accent)[每个线程块整个放到一个 SM 上，])
    content((1.75, -2.5), text(size: 7.5pt, fill: accent)[块与块之间互不等待])
  } else if stage == 4 {
    // 合并访存：16 个线程（代表 32 个）访问 4 字节的数，显存按 32 字节的扇区传输
    let cw = 0.38
    let strip(y, n) = {
      for k in range(n) {
        rect((k * cw, y), ((k + 1) * cw, y + 0.45), fill: white, stroke: 0.4pt + luma(170))
      }
      for s in range(int(n / 8) + 1) {
        line((s * 8 * cw, y - 0.12), (s * 8 * cw, y + 0.57), stroke: 1.1pt + ink)
      }
    }
    let panel(y0, title, idx, note, good) = {
      content((-0.2, y0 + 1.9), anchor: "west", text(size: 8.5pt, weight: "bold", title))
      for t in range(16) {
        circle((t * 0.5 + 0.3, y0 + 1.25), radius: 0.17, fill: accent.lighten(55%), stroke: none)
      }
      let n = 48
      strip(y0, n)
      let touched = ()
      for t in range(16) {
        let a = idx(t)
        if a < n {
          rect((a * cw, y0), ((a + 1) * cw, y0 + 0.45), fill: accent.lighten(30%), stroke: 0.4pt + luma(170))
          line((t * 0.5 + 0.3, y0 + 1.07), (a * cw + cw / 2, y0 + 0.5), stroke: 0.5pt + ink.lighten(30%))
          let s = int(a / 8)
          if s not in touched { touched.push(s) }
        }
      }
      for s in touched {
        rect((s * 8 * cw, y0 - 0.08), ((s + 1) * 8 * cw, y0 + 0.53), stroke: 1.3pt + (if good { accent } else { bad }), fill: none)
      }
      content((n * cw + 0.3, y0 + 0.25), anchor: "west", text(size: 8pt, fill: if good { accent } else { bad }, note))
    }
    panel(2.6, [相邻线程访问相邻的数], t => t, [搬 2 个扇区，全部有用], true)
    panel(0.0, [相邻线程隔 3 个数访问], t => t * 3, [搬 6 个扇区，只有三分之一有用], false)
    content((0, -0.7), anchor: "west", text(size: 7.5pt)[每个小格是 4 字节，粗线之间是一个 32 字节的扇区；图中只画了 16 个线程，后一种访问还会延续到图外])
  } else if stage == 5 {
    // 共享内存分块：C 的一块由一个线程块计算，沿 k 方向每次把 A 和 B 各一块搬进共享内存
    let n = 6
    let s = 0.55
    // B 在上方，A 在左边，C 在右下
    let bx = 4.2
    let by = 4.2
    let ax = 0.0
    let ay = 0.0
    let grid(x0, y0, name, hl) = {
      for i in range(n) { for j in range(n) {
        let h = hl(i, j)
        rect((x0 + j * s, y0 + (n - 1 - i) * s), (x0 + (j + 1) * s, y0 + (n - i) * s),
          fill: if h == 2 { accent } else if h == 1 { accent.lighten(70%) } else { white }, stroke: 0.5pt + luma(160))
      } }
      rect((x0, y0), (x0 + n * s, y0 + n * s), stroke: 1.1pt + ink)
      content((x0 - 0.2, y0 + n * s / 2), anchor: "east", text(weight: "bold", name))
    }
    let ci = 2
    let cj = 3
    let kk = 1
    grid(ax, ay, [A], (i, j) => if i == ci and j == kk { 2 } else if i == ci { 1 } else { 0 })
    grid(bx, by, [B], (i, j) => if j == cj and i == kk { 2 } else if j == cj { 1 } else { 0 })
    grid(bx, ay, [C], (i, j) => if i == ci and j == cj { 2 } else { 0 })
    content((bx + n * s / 2, ay - 0.5), text(size: 8pt)[深色的一块由一个线程块计算])
    // 共享内存，在 C 的下方
    let sx = bx
    rect((sx, -3.6), (sx + 3.3, -1.1), radius: 0.15, fill: accent.lighten(88%), stroke: 1.2pt + accent)
    content((sx + 1.65, -1.45), text(size: 8pt, fill: accent, weight: "bold")[共享内存])
    rect((sx + 0.35, -3.3), (sx + 1.35, -2.0), fill: accent, stroke: none)
    content((sx + 0.85, -2.65), text(size: 8pt, fill: white)[A 块])
    rect((sx + 1.95, -3.3), (sx + 2.95, -2.0), fill: accent, stroke: none)
    content((sx + 2.45, -2.65), text(size: 8pt, fill: white)[B 块])
    bezier((ax + (kk + 0.5) * s, ay + (n - 1 - ci) * s), (sx + 0.35, -2.65), (ax + (kk + 0.5) * s, -2.65),
      stroke: 1.1pt + accent, mark: am(accent))
    bezier((bx + (cj + 1) * s, by + (n - kk - 0.5) * s), (sx + 2.95, -2.65), (bx + n * s + 3.6, by + (n - kk - 0.5) * s), (bx + n * s + 3.6, -2.65),
      stroke: 1.1pt + accent, mark: am(accent))
    content((sx + 1.65, -4.05), text(size: 7.5pt)[每个数从显存读一次，在共享内存里被一整行或一整列的线程重复使用])
    content((bx - 1.0, by + n * s / 2 + 0.25), anchor: "east", text(size: 7.5pt)[沿浅色的条带])
    content((bx - 1.0, by + n * s / 2 - 0.25), anchor: "east", text(size: 7.5pt)[每次前进一块])
  } else if stage == 6 {
    // 左：一条标量乘加指令。右：一条矩阵乘加指令
    let u = 0.5
    let sq(x, y, lab, c, light) = {
      rect((x, y), (x + u, y + u), fill: c, stroke: 0.5pt + luma(150))
      content((x + u / 2, y + u / 2), text(size: 8pt, fill: if light { ink } else { white }, lab))
    }
    content((2.4, 3.4), text(weight: "bold")[CUDA 核心：一条指令一次乘加])
    sq(0.6, 1.6, [a], accent.lighten(45%), true)
    content((1.35, 1.85), text(size: 11pt)[×])
    sq(1.8, 1.6, [b], accent.lighten(45%), true)
    content((2.55, 1.85), text(size: 11pt)[+])
    sq(3.0, 1.6, [c], accent, false)
    content((3.75, 1.85), text(size: 11pt)[=])
    sq(4.2, 1.6, [d], accent, false)
    content((2.4, 0.75), text(size: 8pt)[读 2 个数，做 1 次乘加])
    content((2.4, 0.15), text(size: 8pt)[取指、译码、调度的开销由这 1 次乘加独自承担])
    line((5.8, -0.4), (5.8, 3.6), stroke: (paint: luma(170), thickness: 0.8pt, dash: "dashed"))
    let ox = 6.6
    content((ox + 3.7, 3.4), text(weight: "bold")[张量核心：一条指令一块 $4 times 4$ 矩阵])
    let g = 0.34
    let blk(x, lab, c, light) = {
      for i in range(4) { for j in range(4) {
        rect((x + j * g, 1.4 + i * g), (x + (j + 1) * g, 1.4 + (i + 1) * g), fill: c, stroke: 0.4pt + white)
      } }
      rect((x, 1.4), (x + 4 * g, 1.4 + 4 * g), stroke: 0.6pt + ink)
      content((x + 2 * g, 1.05), text(size: 8pt, fill: if light { ink } else { accent }, lab))
    }
    blk(ox, [A（半精度）], accent.lighten(45%), true)
    content((ox + 1.68, 2.08), text(size: 11pt)[×])
    blk(ox + 2.0, [B（半精度）], accent.lighten(45%), true)
    content((ox + 3.68, 2.08), text(size: 11pt)[+])
    blk(ox + 4.0, [C（单精度）], accent, false)
    content((ox + 5.68, 2.08), text(size: 11pt)[=])
    blk(ox + 6.0, [D（单精度）], accent, false)
    content((ox + 3.7, 0.4), text(size: 8pt)[读 32 个数，做 64 次乘加，也就是 128 次浮点运算])
    content((ox + 3.7, -0.2), text(size: 8pt)[乘法在低精度上做，累加在高精度上做])
    content((7.0, -1.1), text(size: 8pt, fill: accent)[H100 的 CUDA 核心单精度峰值约 67 TFLOP/s，BF16 张量核心约 989 TFLOP/s])
  } else if stage == 7 {
    // 存储与互连的阶梯：越往外容量越大，带宽越低
    let rows = (
      (2.6, [寄存器], [每个 SM 256 KB，约 1 个周期], 25%),
      (3.8, [共享内存与 L1], [每个 SM 256 KB，约 20 个周期], 40%),
      (5.0, [L2 缓存], [50 MB，约 200 个周期], 55%),
      (6.4, [HBM 显存], [80 GB，3.35 TB/s，约 400 个周期], 68%),
      (8.4, [NVLink（到同一节点的 GPU）], [每块 GPU 900 GB/s], 80%),
      (10.4, [PCIe 与网络（到主机与其他节点）], [64 GB/s 与每块 GPU 50 GB/s], 90%),
    )
    for (i, (w, name, num, lt)) in rows.enumerate() {
      let y = -i * 0.95
      rect((-w / 2, y - 0.36), (w / 2, y + 0.36), radius: 0.08, fill: accent.lighten(lt), stroke: 0.9pt + accent)
      content((0, y), text(size: 8.5pt, name))
      content((5.6, y), anchor: "west", text(size: 8pt, fill: accent, num))
    }
    content((0, -5.9), text(size: 8pt)[越往下容量越大，带宽越低，延迟越长])
  }
})
