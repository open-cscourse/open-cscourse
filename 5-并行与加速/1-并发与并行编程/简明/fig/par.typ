// 并发程序是一张先后关系图。stage 0 竞态，1 锁加的边，2 条件同步与死锁，3 工作量与深度，4 工作窃取，5 阿姆达尔定律。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let am(c) = (end: ">", fill: c, scale: 0.7)
// 一个操作结点：圆角矩形，中心在 p
#let node(p, label, w: 2.4, fg: ink, bg: white, st: ink) = {
  import draw: *
  rect((p.at(0) - w / 2, p.at(1) - 0.32), (p.at(0) + w / 2, p.at(1) + 0.32), radius: 0.12, fill: bg, stroke: 1.1pt + st)
  content(p, text(size: 8pt, fill: fg, label))
}
#let edge(a, b, c: ink, th: 1.1pt, dash: none) = {
  import draw: *
  line(a, b, stroke: (paint: c, thickness: th, dash: dash), mark: am(c))
}
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 两个线程各执行一次 cnt++，结点的高度表示一种可能的执行时刻
    let xa = 0
    let xb = 4.6
    let dy = 0.95
    content((xa, 0.9), text(weight: "bold")[线程 A])
    content((xb, 0.9), text(weight: "bold")[线程 B])
    let A = ((1, [读 cnt，得 0]), (3, [加一]), (5, [写 cnt = 1]))
    let B = ((2, [读 cnt，得 0]), (4, [加一]), (6, [写 cnt = 1]))
    for (col, x) in ((A, xa), (B, xb)) {
      for (i, (t, l)) in col.enumerate() {
        node((x, -t * dy), l)
        if i > 0 { edge((x, -col.at(i - 1).at(0) * dy - 0.32), (x, -t * dy + 0.32)) }
      }
    }
    // 冲突的两次访问之间没有路径
    line((xa + 1.2, -5 * dy), (xb - 1.2, -2 * dy), stroke: (paint: bad, thickness: 1pt, dash: "dashed"))
    line((xa + 1.2, -1 * dy), (xb - 1.2, -6 * dy), stroke: (paint: bad, thickness: 1pt, dash: "dashed"))
    line((-2.2, 0.35), (-2.2, -6.4 * dy), stroke: 0.8pt + ink.lighten(40%), mark: am(ink.lighten(40%)))
    content((-2.5, -3.5 * dy), anchor: "east", text(size: 7.5pt)[时间])
    content((7.2, -2.2), anchor: "west", text(size: 8pt, fill: bad)[红色虚线连着的两次访问 \ 之间没有任何箭头路径， \ 谁先谁后都有可能])
    content((7.2, -4.6), anchor: "west", text(size: 8.5pt, fill: bad, weight: "bold")[这种顺序下 cnt = 1])
  } else if stage == 1 {
    // 加锁：解锁到下一次加锁之间多了一条边
    let xa = 0
    let xb = 4.6
    let dy = 0.95
    content((xa, 0.9), text(weight: "bold")[线程 A])
    content((xb, 0.9), text(weight: "bold")[线程 B])
    let A = ((1, [加锁]), (2, [读 cnt，得 0]), (3, [加一]), (4, [写 cnt = 1]), (5, [解锁]))
    let B = ((1.5, [请求加锁]), (6, [得到锁]), (7, [读 cnt，得 1]), (8, [加一]), (9, [写 cnt = 2]), (10, [解锁]))
    for (col, x) in ((A, xa), (B, xb)) {
      for (i, (t, l)) in col.enumerate() {
        let lk = l in ([加锁], [解锁], [请求加锁], [得到锁])
        node((x, -t * dy), l, bg: if lk { accent.lighten(80%) } else { white }, st: if lk { accent } else { ink })
        if i > 0 {
          let wait = col == B and i == 1
          edge((x, -col.at(i - 1).at(0) * dy - 0.32), (x, -t * dy + 0.32),
            c: if wait { bad } else { ink }, dash: if wait { "dotted" } else { none })
        }
      }
    }
    content((xb + 1.4, -3.7 * dy), anchor: "west", text(size: 7.5pt, fill: bad)[等待])
    edge((xa + 1.2, -5 * dy), (xb - 1.2, -6 * dy), c: accent, th: 1.6pt)
    content((7.6, -2.0), anchor: "west", text(size: 8pt, fill: accent)[锁在解锁和下一次加锁之间 \ 加了一条边，两个临界区 \ 从此有了先后])
    content((7.6, -4.4), anchor: "west", text(size: 8pt)[边的方向在运行时才决定， \ 但两种方向的结果都是对的])
    content((7.6, -6.6), anchor: "west", text(size: 8.5pt, fill: accent, weight: "bold")[cnt = 2])
  } else if stage == 2 {
    // 左：生产者与消费者，一条指定方向的边。右：等待边成环就是死锁
    content((0.0, 1.0), text(weight: "bold")[生产者])
    content((4.2, 1.0), text(weight: "bold")[消费者])
    node((0, 0), [算出 x])
    node((0, -1.2), [放进队列])
    node((0, -2.4), [算下一个])
    node((4.2, -1.2), [等队列非空])
    node((4.2, -2.4), [取出 x])
    node((4.2, -3.6), [使用 x])
    edge((0, -0.32), (0, -1.2 + 0.32))
    edge((0, -1.52), (0, -2.08))
    edge((4.2, -1.52), (4.2, -2.08), c: bad, dash: "dotted")
    edge((4.2, -2.72), (4.2, -3.28))
    edge((1.2, -1.2), (3.0, -2.3), c: accent, th: 1.6pt)
    content((2.1, -4.5), text(size: 8pt, fill: accent)[条件同步加的是一条方向固定的边])
    // 死锁
    let ox = 9.6
    content((ox + 2.2, 1.0), text(weight: "bold")[死锁])
    node((ox, 0), [A 持有锁 1], bg: accent.lighten(80%), st: accent)
    node((ox + 4.4, 0), [B 持有锁 2], bg: accent.lighten(80%), st: accent)
    node((ox, -2.6), [A 等锁 2])
    node((ox + 4.4, -2.6), [B 等锁 1])
    edge((ox, -0.32), (ox, -2.28))
    edge((ox + 4.4, -0.32), (ox + 4.4, -2.28))
    // 等待边：A 等锁 2 要等 B 先解锁，B 等锁 1 要等 A 先解锁
    edge((ox + 1.2, -2.45), (ox + 3.2, -0.25), c: bad, th: 1.4pt)
    edge((ox + 3.2, -2.45), (ox + 1.2, -0.25), c: bad, th: 1.4pt)
    content((ox + 2.2, -3.6), text(size: 8pt, fill: bad)[两条等待边和程序顺序连成一个环，])
    content((ox + 2.2, -4.15), text(size: 8pt, fill: bad)[环上的结点谁也等不到对方])
  } else if stage == 3 {
    // 求 8 个数之和。左边一条链，右边一棵树
    let r = 0.32
    let leaf(p, l) = {
      circle(p, radius: r, fill: luma(235), stroke: 1pt + ink)
      content(p, text(size: 7.5pt, l))
    }
    let op(p, hl: false) = {
      circle(p, radius: r, fill: if hl { accent.lighten(65%) } else { white }, stroke: 1.1pt + accent)
      content(p, text(size: 9pt, fill: accent, weight: "bold")[+])
    }
    // 链
    content((2.6, 1.2), text(weight: "bold")[依次累加])
    let prev = (0, 0.3)
    let ops = ()
    for k in range(1, 8) {
      let p = (k * 0.75, -k * 0.62 - 0.3)
      line(prev, p, stroke: 1pt + accent)
      line((k * 0.75, 0.3), p, stroke: 0.8pt + ink.lighten(30%))
      ops.push(p)
      prev = p
    }
    for p in ops { op(p, hl: true) }
    for k in range(8) { leaf((k * 0.75, 0.3), [$a_#k$]) }
    content((2.6, -5.0), text(size: 8pt)[工作量 7 次加法，深度 7])
    // 树
    let ox = 8.4
    content((ox + 2.6, 1.2), text(weight: "bold")[两两相加])
    let lvl = range(8).map(k => (ox + k * 0.75, 0.3))
    let leaves = lvl
    let tops = ()
    let depth = 0
    while lvl.len() > 1 {
      depth += 1
      let nxt = ()
      for k in range(int(lvl.len() / 2)) {
        let a = lvl.at(2 * k)
        let b = lvl.at(2 * k + 1)
        let p = ((a.at(0) + b.at(0)) / 2, 0.3 - depth * 1.35)
        line(a, p, stroke: 1pt + accent)
        line(b, p, stroke: 1pt + accent)
        tops.push((p, k == 0))
        nxt.push(p)
      }
      lvl = nxt
    }
    for (p, h) in tops { op(p, hl: h) }
    for (k, p) in leaves.enumerate() { leaf(p, [$a_#k$]) }
    content((ox + 2.6, -5.0), text(size: 8pt)[工作量仍是 7 次加法，深度 3])
    content((7.2, -6.0), text(size: 8pt, fill: accent)[深色结点是最长路径上的结点，它的长度就是深度])
  } else if stage == 4 {
    // 工作窃取：每个工作线程一个双端队列，空闲者从别人队列的另一端偷最大的任务
    let w = 2.6
    for (i, (n, items)) in ((0, (4, 2, 1)), (1, (2, 1)), (2, ()), (3, (1,))).enumerate() {
      let x = i * 3.6
      content((x + w / 2, 1.0), text(weight: "bold")[工作线程 #i])
      rect((x, -3.6), (x + w, 0.4), radius: 0.1, stroke: 1.1pt + ink, fill: luma(248))
      for (j, s) in items.enumerate() {
        let y = -3.4 + j * 1.0
        rect((x + 0.3, y), (x + w - 0.3, y + 0.8), radius: 0.08, fill: accent.lighten((85 - s * 12) * 1%),
          stroke: 1pt + accent)
        content((x + w / 2, y + 0.4), text(size: 7.5pt, fill: accent)[#(if s == 4 { [大任务] } else if s == 2 { [中任务] } else { [小任务] })])
      }
    }
    content((-0.3, 0.0), anchor: "east", text(size: 7.5pt)[新任务在这一端])
    content((-0.3, -3.2), anchor: "east", text(size: 7.5pt)[窃取从这一端])
    bezier((0 + w - 0.2, -3.0), (7.2 + 0.4, -3.0), (3.6, -5.2), (6.4, -5.2), stroke: 1.4pt + accent, mark: am(accent))
    content((5.3, -5.0), text(size: 8pt, fill: accent)[空闲的线程 2 偷走线程 0 最早压入的大任务])
    content((5.3, -5.7), text(size: 8pt)[自己的任务从另一端取，两者很少争同一个位置])
  } else if stage == 5 {
    // 加速比随核数的变化，横轴 1 到 64 个核，纵轴 0 到 64 倍
    let sx = 0.16
    let sy = 0.08
    line((0, 0), (64 * sx + 0.4, 0), stroke: 0.9pt + ink, mark: am(ink))
    line((0, 0), (0, 64 * sy + 0.4), stroke: 0.9pt + ink, mark: am(ink))
    for v in (1, 16, 32, 48, 64) {
      line((v * sx, 0), (v * sx, -0.12), stroke: 0.8pt + ink)
      content((v * sx, -0.45), text(size: 7.5pt)[#v])
      line((0, v * sy), (-0.12, v * sy), stroke: 0.8pt + ink)
      content((-0.25, v * sy), anchor: "east", text(size: 7.5pt)[#v])
    }
    content((32 * sx, -1.1), text(size: 8pt)[核数 p])
    content((-1.4, 32 * sy), angle: 90deg, text(size: 8pt)[加速比])
    line((sx, sy), (64 * sx, 64 * sy), stroke: (paint: ink.lighten(40%), thickness: 0.9pt, dash: "dashed"))
    content((52 * sx, 60 * sy), anchor: "east", text(size: 7.5pt, fill: ink.lighten(20%))[没有串行部分])
    for (sv, lab, c) in ((0.01, [s = 1%], accent), (0.05, [s = 5%], accent.darken(20%)), (0.1, [s = 10%], bad)) {
      let pts = range(1, 65).map(q => (q * sx, sy / (sv + (1 - sv) / q)))
      line(..pts, stroke: 1.4pt + c)
      let last = pts.last()
      content((last.at(0) + 0.15, last.at(1)), anchor: "west", text(size: 8pt, fill: c, lab))
    }
  }
})
