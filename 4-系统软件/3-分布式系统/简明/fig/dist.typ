// 分布式系统：多数派与复制的日志。stage 0 三种失败，1 多数派相交，2 日志复制，3 两阶段提交，4 分片与副本组，5 MapReduce。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let light = accent.lighten(88%)
#let grey = luma(240)
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt, w: 1.2pt, bold: false) = {
  import draw: *
  rect(a, b, fill: fl, stroke: w + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, weight: if bold { "bold" } else { "regular" }, label))
}
#let arr(..p, c: ink, w: 1.2pt, dash: none) = {
  import draw: *
  line(..p, stroke: (paint: c, thickness: w, dash: dash), mark: (end: ">", fill: c, scale: 0.65))
}
#let small(x) = text(size: 7.5pt, x)
#let cross(p, s: 0.3) = {
  import draw: *
  line((p.at(0) - s, p.at(1) - s), (p.at(0) + s, p.at(1) + s), stroke: 1.8pt + bad)
  line((p.at(0) - s, p.at(1) + s), (p.at(0) + s, p.at(1) - s), stroke: 1.8pt + bad)
}
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    let panel(x0, title, k) = {
      content((x0 + 2.0, 6.6), text(weight: "bold", fill: accent, title))
      line((x0, 6.0), (x0, 0.6), stroke: 1pt + ink)
      line((x0 + 4, 6.0), (x0 + 4, 0.6), stroke: 1pt + ink)
      content((x0, 6.3), small[客户端]); content((x0 + 4, 6.3), small[服务器])
      arr((x0, 5.4), (x0 + 4, 4.4), c: accent)
      if k == 0 { cross((x0 + 2, 4.9)); content((x0 + 4.2, 4.4), anchor: "west", small[没有执行]) }
      if k == 1 {
        bx((x0 + 3.3, 3.6), (x0 + 4.7, 4.2), [崩溃], sz: 7.5pt, sc: bad)
        content((x0 + 4.2, 3.2), anchor: "north-east", small[没有执行])
      }
      if k == 2 {
        content((x0 + 4.2, 4.0), anchor: "west", small[已经执行])
        arr((x0 + 4, 3.5), (x0, 2.5), c: ink, dash: "dashed")
        cross((x0 + 2, 3.0))
      }
      line((x0, 1.3), (x0, 1.3), stroke: 0pt)
      content((x0, 1.1), anchor: "west", text(size: 7.5pt, fill: bad)[等不到回音])
    }
    panel(0, [请求丢失], 0)
    panel(7.5, [服务器崩溃], 1)
    panel(15, [应答丢失], 2)
    content((10.2, -0.3), small[三种情况下客户端看到的完全相同，却要求完全不同的处理：第一种应当重发，第三种重发就会执行两次])
  } else if stage == 1 {
    let c = (0, 0)
    let R = 3.0
    let nodes = range(5).map(k => (4 + R * calc.cos((90 + 72 * k) * 1deg), R * calc.sin((90 + 72 * k) * 1deg)))
    // 多数派 A：节点 0 1 2；多数派 B：节点 2 3 4
    line(nodes.at(0), nodes.at(1), nodes.at(2), close: true, stroke: (paint: accent, thickness: 1.6pt), fill: accent.transparentize(80%))
    line(nodes.at(2), nodes.at(3), nodes.at(4), close: true, stroke: (paint: bad, thickness: 1.6pt, dash: "dashed"), fill: bad.transparentize(88%))
    for (k, p) in nodes.enumerate() {
      let both = k == 2
      circle(p, radius: 0.55, fill: if both { accent.lighten(40%) } else { white }, stroke: 1.4pt + if both { bad } else { ink })
      content(p, text(weight: "bold", [S#(k + 1)]))
    }
    content((-7.3, 2.6), anchor: "west", text(size: 8pt, fill: accent)[多数派甲：S1、S2、S3])
    content((-7.3, 1.9), anchor: "west", text(size: 8pt, fill: bad)[多数派乙：S3、S4、S5])
    content((-7.3, 0.9), anchor: "west", text(size: 8pt)[五个节点中任取两个多数派， \ 至少共有一个节点（S3）])
    content((-7.3, -0.6), anchor: "west", small[因此乙一定能从 S3 得知甲已做出的决定])
  } else if stage == 2 {
    let logs = (4, 4, 3, 1, 2)
    let names = ([S1（领导者）], [S2], [S3], [S4], [S5])
    // 每个节点的日志条数，已提交到第 3 条
    let counts = (5, 5, 4, 2, 3)
    for (i, n) in counts.enumerate() {
      let y = 3.6 - i * 1.0
      content((-0.2, y), anchor: "east", small(names.at(i)))
      for j in range(5) {
        let has = j < n
        let committed = j < 4
        rect((j * 1.0, y - 0.35), (j * 1.0 + 0.9, y + 0.35), radius: 0.05,
          fill: if has and committed { accent.lighten(40%) } else if has { white } else { none },
          stroke: if has { 1pt + accent } else { (paint: luma(200), thickness: 0.6pt, dash: "dotted") })
        if has { content((j * 1.0 + 0.45, y), text(size: 7pt, [#(j + 1)])) }
      }
    }
    content((2.5, 4.4), small[日志条目的序号])
    line((3.95, 4.15), (3.95, -1.25), stroke: (paint: bad, dash: "dashed", thickness: 1pt))
    content((4.0, -1.55), text(size: 7.5pt, fill: bad)[已提交的位置])
    content((8.9, 2.5), anchor: "west", small[深色表示该条目已经保存在])
    content((8.9, 2.0), anchor: "west", small[至少三个节点上，即已提交，])
    content((8.9, 1.5), anchor: "west", small[领导者可以把它交给状态机])
    content((8.9, 0.6), anchor: "west", small[第 5 条只在两个节点上，])
    content((8.9, 0.1), anchor: "west", small[没有提交，随时可能被丢弃])
  } else if stage == 3 {
    let xs = (0, 5, 10)
    let ns = ([协调者], [参与者甲], [参与者乙])
    for (i, x) in xs.enumerate() {
      content((x, 7.2), text(weight: "bold", ns.at(i)))
      line((x, 6.8), (x, 0.4), stroke: 1pt + ink)
    }
    rect((4.6, 3.8), (5.4, 5.0), fill: bad.transparentize(85%), stroke: none)
    rect((9.6, 3.8), (10.4, 5.0), fill: bad.transparentize(85%), stroke: none)
    arr((0, 6.4), (5, 5.8), c: accent); arr((0, 6.4), (10, 5.6), c: accent)
    content((2.4, 6.55), text(size: 7.5pt, fill: accent)[准备？])
    arr((5, 5.0), (0, 4.4), c: accent, dash: "dashed"); arr((10, 4.9), (0, 4.2), c: accent, dash: "dashed")
    content((2.6, 4.95), text(size: 7.5pt, fill: accent)[同意（写入日志后）])
    arr((0, 3.0), (5, 2.4), c: luma(170)); arr((0, 3.0), (10, 2.2), c: luma(170))
    content((3.6, 3.3), text(size: 7.5pt, fill: luma(130))[提交（协调者崩溃后不会发出）])
    arr((5, 1.8), (0, 1.2), c: luma(170), dash: "dashed"); arr((10, 1.8), (0, 1.0), c: luma(170), dash: "dashed")
    cross((0, 3.7))
    content((-0.5, 3.7), anchor: "east", text(size: 7.5pt, fill: bad)[协调者崩溃])
    content((11.0, 4.4), anchor: "west", text(size: 7.5pt, fill: bad)[已经投了同意票，既不能 \ 提交也不能中止，只能等])
  } else if stage == 4 {
    bx((5.0, 7.0), (9.0, 8.2), [客户端], fl: grey)
    for g in range(3) {
      let x = g * 6.2
      rect((x - 0.5, 1.6), (x + 4.7, 5.4), radius: 0.2, stroke: 1.4pt + accent, fill: light)
      content((x + 2.1, 5.0), text(size: 8pt, fill: accent, weight: "bold")[分片 #(g + 1) 的副本组])
      for r in range(3) {
        circle((x + 0.6 + r * 1.5, 3.0), radius: 0.45, fill: if r == 0 { accent.lighten(40%) } else { white }, stroke: 1.2pt + accent)
        content((x + 0.6 + r * 1.5, 3.0), small[#("L" + "FF").at(r)])
      }
      content((x + 2.1, 2.0), small[Raft 保持三份一致])
      arr((7.0, 7.0), (x + 2.1, 5.4), c: ink, w: 0.9pt)
    }
    content((7.0, 6.3), small[按键的哈希选分片])
    line((0.6, 1.6), (0.6, 0.8), (6.8, 0.8), (6.8, 1.6), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"), mark: (start: ">", end: ">", fill: bad, scale: 0.6))
    content((3.7, 0.4), text(size: 7.5pt, fill: bad)[跨分片的事务：两个领导者之间做两阶段提交])
    content((7.0, -0.5), small[L 是领导者，F 是跟随者])
  } else if stage == 5 {
    content((1.2, 6.7), text(weight: "bold", fill: accent)[输入分片])
    content((6.0, 6.7), text(weight: "bold", fill: accent)[map 任务])
    content((12.0, 6.7), text(weight: "bold", fill: accent)[reduce 任务])
    for i in range(3) {
      let y = 5.3 - i * 2.2
      bx((0, y - 0.5), (2.4, y + 0.5), [分片 #(i + 1)], sz: 7.5pt, fl: grey)
      bx((4.8, y - 0.5), (7.2, y + 0.5), [map #(i + 1)], sz: 7.5pt, sc: accent, fl: light)
      arr((2.4, y), (4.8, y), c: ink, w: 1pt)
    }
    for j in range(2) {
      let y = 4.2 - j * 2.2
      bx((10.8, y - 0.5), (13.2, y + 0.5), [reduce #(j + 1)], sz: 7.5pt, sc: accent, fl: light)
      bx((14.8, y - 0.5), (17.0, y + 0.5), [输出 #(j + 1)], sz: 7.5pt, fl: grey)
      arr((13.2, y), (14.8, y), c: ink, w: 1pt)
      for i in range(3) {
        arr((7.2, 5.3 - i * 2.2), (10.8, y), c: accent, w: 0.7pt)
      }
    }
    content((9.0, 7.6), small[按键的哈希，把每个键送到负责它的 reduce])
    cross((7.7, 0.9), s: 0.25)
    content((8.6, 0.2), anchor: "west", text(size: 7.5pt, fill: bad)[map 3 所在的机器失败：换一台机器重新执行，])
    content((8.6, -0.3), anchor: "west", text(size: 7.5pt, fill: bad)[因为任务是确定的，结果与第一次相同])
  }
})
