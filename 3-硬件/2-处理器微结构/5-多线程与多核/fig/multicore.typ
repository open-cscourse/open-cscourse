// 多核部分的图：共享内存的双核、数据竞争、原子指令、缓存带来的副本问题、异构多核、阿姆达尔定律。
// 用法：typst compile --root <仓库根> --input fig=race multicore.typ multicore-race.svg
// 蓝色表示这一步新加的内容，红色表示错误的结果。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#let which = sys.inputs.at("fig", default: "shared")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let col(k) = if k == "a" { accent } else if k == "r" { bad } else if k == "g" { luma(140) } else { ink }
#let fillc(k) = if k == "a" { accent.lighten(85%) } else if k == "r" { bad.lighten(88%) } else { luma(238) }

#canvas(length: 0.62cm, {
  import draw: *
  let blk(x0, y0, x1, y1, label, k: "n", size: 7pt) = {
    rect((x0, y0), (x1, y1), radius: 0.12, fill: fillc(k), stroke: 0.8pt + col(k))
    content(((x0 + x1) / 2, (y0 + y1) / 2), text(size: size, fill: col(k), label))
  }
  let arr(..pts, k: "n", both: false) = line(..pts, stroke: 1pt + col(k),
    mark: (end: ">", start: if both { ">" } else { none }, fill: col(k), scale: 0.5))
  let tag(p, t, k: "n", anchor: "south", size: 6.5pt) = content(p, anchor: anchor, text(size: size, fill: col(k), t))

  if which == "shared" {
    // 两个核，各有自己的 PC、寄存器堆和流水线，共享同一块存储器
    for (i, k) in ((0, "n"), (1, "a")) {
      let x = i * 8.4
      rect((x, 2.4), (x + 7.2, 6.6), radius: 0.15, fill: white, stroke: 0.8pt + col(k))
      content((x + 3.6, 6.2), text(weight: "bold", fill: col(k))[核 #i])
      blk(x + 0.4, 4.6, x + 2.7, 5.6, [PC #i], k: k)
      blk(x + 3.2, 4.6, x + 6.8, 5.6, [寄存器堆 #i], k: k)
      blk(x + 0.4, 2.8, x + 6.8, 4.1, [五级流水线 #i], k: k)
      arr((x + 3.6, 2.4), (x + 3.6, 1.2), k: k, both: true)
    }
    line((3.6, 1.2), (12.0, 1.2), stroke: 1.4pt + accent)
    blk(2.0, -1.1, 13.6, 0.0, [共享的存储器（指令与数据）], k: "a")
    arr((7.8, 1.2), (7.8, 0.0), k: "a", both: true)
    tag((8.1, 0.6), [两个核依次访问存储器], k: "a", anchor: "west")
  } else if which == "race" {
    // 两个核各执行 lw、addi、sw，节奏完全一致（核 1 与核 0 同时开始）
    let cx = (3.6, 7.8, 12.0)
    let ops = (([lw x5, 0(x1)], [读到 0]), ([addi x5, x5, 1], [x5 = 1]), ([sw x5, 0(x1)], [写入 1]))
    tag((1.0, 3.4), [核 0], anchor: "east", size: 7pt)
    tag((1.0, 1.5), [核 1], anchor: "east", size: 7pt)
    for (i, x) in cx.enumerate() {
      let k = if i == 2 { "r" } else { "n" }
      blk(x - 1.8, 2.9, x + 1.8, 3.9, text(size: 6.5pt)[#ops.at(i).at(0)])
      blk(x - 1.8, 1.0, x + 1.8, 2.0, text(size: 6.5pt)[#ops.at(i).at(0)])
      tag((x, 3.95), ops.at(i).at(1), size: 6.5pt)
      tag((x, 0.95), ops.at(i).at(1), anchor: "north", size: 6.5pt)
    }
    // 内存中的计数器
    let vals = ("0", "0", "1，被核 1 的写入覆盖为 1")
    line((1.8, -1.0), (13.8, -1.0), stroke: 0.6pt + luma(150))
    tag((1.0, -1.6), [内存中的计数器], anchor: "east", size: 7pt)
    for (i, x) in cx.enumerate() {
      blk(x - 1.8, -2.4, x + 1.8, -1.1, if i == 2 { text(size: 6.5pt)[1\ 覆盖了核 0 写入的 1] } else { vals.at(i) }, k: if i == 2 { "r" } else { "n" })
    }
    tag((7.8, -2.6), [两个核各加了一次，期望得到 2，实际只有 1，另一次加法丢失了。], k: "r", anchor: "north")
  } else if which == "amo" {
    // amoadd.w：读、加、写由存储器一次完成，两个核的请求依次被服务
    tag((1.0, 3.4), [核 0], anchor: "east", size: 7pt)
    tag((1.0, 1.5), [核 1], anchor: "east", size: 7pt)
    blk(2.0, 2.9, 6.4, 3.9, text(size: 6.5pt)[amoadd.w x5, x2, (x1)], k: "a")
    blk(7.2, 1.0, 11.6, 2.0, text(size: 6.5pt)[amoadd.w x5, x2, (x1)], k: "a")
    tag((4.2, 3.95), [x5 得到 0，内存变为 1], k: "a")
    tag((9.7, 0.55), [x5 得到 1，内存变为 2], k: "a", anchor: "west")
    tag((1.0, -1.6), [内存中的计数器], anchor: "east", size: 7pt)
    line((1.8, -1.0), (13.8, -1.0), stroke: 0.6pt + luma(150))
    blk(2.0, -2.1, 6.4, -1.1, [0 变成 1], k: "a")
    blk(7.2, -2.1, 11.6, -1.1, [1 变成 2], k: "a")
    tag((7.0, -2.4), [每次读、加、写在存储器里不可分割，两个核的请求只能一前一后，结果恰为 2。], k: "a", anchor: "north")
    arr((4.2, 2.9), (4.2, -1.1), k: "a")
    arr((9.4, 1.0), (9.4, -1.1), k: "a")
  } else if which == "cache" {
    // 两个核各有私有缓存，各保存一份同一个地址的副本
    for (i, k) in ((0, "n"), (1, "n")) {
      let x = i * 8.4
      blk(x + 1.2, 6.0, x + 5.4, 7.2, [核 #i])
      blk(x + 1.2, 3.6, x + 5.4, 5.0, text(size: 6.5pt)[私有缓存 #i], k: "a")
      arr((x + 3.3, 6.0), (x + 3.3, 5.0), k: "a", both: true)
    }
    blk(1.7, 3.8, 4.4, 4.5, [x = 1], k: "r")
    blk(10.1, 3.8, 12.8, 4.5, [x = 0], k: "r")
    blk(3.2, 0.0, 10.4, 1.2, [主存：x = 0])
    arr((3.3, 3.6), (4.8, 1.2), k: "a", both: true)
    arr((11.7, 3.6), (9.0, 1.2), k: "a", both: true)
    tag((3.5, 5.5), [核 0 把 x 改成 1], k: "r", anchor: "west")
    tag((11.5, 5.5), [核 1 手里还是旧值 0], k: "r", anchor: "east")
    tag((7.0, -0.3), [同一个地址有了多份副本，一份被改写之后，其余的副本就过期了。], k: "r", anchor: "north")
  } else if which == "hetero" {
    // 一个大核加几个小核
    rect((0, 1.8), (6.6, 6.4), radius: 0.15, fill: accent.lighten(88%), stroke: 0.8pt + accent)
    content((3.3, 5.9), text(weight: "bold", fill: accent)[大核])
    content((3.3, 4.0), text(size: 6.5pt, fill: accent)[宽发射、乱序、预测精准\ 单线程快，面积和功耗大])
    for i in range(4) {
      let x = 7.6 + calc.rem(i, 2) * 3.8
      let y = 4.2 - calc.quo(i, 2) * 2.4
      blk(x, y, x + 3.4, y + 1.8, text(size: 6.5pt)[小核 #(i + 1)\ 顺序、窄\ 省面积、省电])
    }
    blk(0, -0.1, 14.8, 1.0, [共享的末级缓存和存储器])
    for x in (3.3, 9.3, 13.1) { arr((x, 1.8), (x, 1.0), both: true) }
    tag((7.4, 6.6), [延迟敏感的任务放在大核上，并行的后台任务放在小核上。], k: "a", anchor: "south")
  } else if which == "amdahl" {
    // 阿姆达尔定律：加速比 = 1 / ((1 - p) + p / n)
    let X = 1.0      // 横轴每个 2 的幂的间隔
    let sx(n) = calc.log(n, base: 2) * 2.2
    let sy(s) = s * 0.19
    let curve(p, fast: 1) = range(0, 61).map(i => {
      let n = calc.pow(2, i / 10)
      (sx(n), sy(1 / ((1 - p) / fast + p / n)))
    })
    line((0, 0), (14.2, 0), stroke: 0.7pt + ink, mark: (end: ">", fill: ink, scale: 0.5))
    line((0, 0), (0, 8.0), stroke: 0.7pt + ink, mark: (end: ">", fill: ink, scale: 0.5))
    for e in range(0, 7) {
      line((sx(calc.pow(2, e)), 0), (sx(calc.pow(2, e)), -0.12), stroke: 0.6pt + ink)
      tag((sx(calc.pow(2, e)), -0.15), [#calc.pow(2, e)], anchor: "north", size: 6.5pt)
    }
    tag((13.6, -0.8), [核数 n], anchor: "east", size: 7pt)
    for s in (10, 20, 30, 40) {
      line((0, sy(s)), (-0.12, sy(s)), stroke: 0.6pt + ink)
      tag((-0.2, sy(s)), [#s], anchor: "east", size: 6.5pt)
    }
    tag((-0.2, 8.3), [加速比], anchor: "south-west", size: 7pt)
    line(..curve(0.99), stroke: 1.2pt + luma(90))
    line(..curve(0.9), stroke: 1.2pt + luma(90))
    line(..curve(0.5), stroke: 1.2pt + luma(90))
    line(..curve(0.9, fast: 4), stroke: (paint: accent, thickness: 1.4pt, dash: "dashed"))
    tag((sx(64) + 0.15, sy(39.3)), [并行部分占 99%], anchor: "west", size: 6.5pt)
    tag((sx(64) + 0.15, sy(25.6)), [并行部分占 90%，串行部分放在快 4 倍的核上], anchor: "west", size: 6.5pt, k: "a")
    tag((sx(64) + 0.15, sy(8.8)), [并行部分占 90%，核都一样], anchor: "west", size: 6.5pt)
    tag((sx(64) + 0.15, sy(2.0)), [并行部分占 50%], anchor: "west", size: 6.5pt)
  }
})
