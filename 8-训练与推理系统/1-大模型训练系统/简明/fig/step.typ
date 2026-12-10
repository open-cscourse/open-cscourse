// 一个训练步，以及把它切开的四个方向。
// stage 0 训练步与显存账，1 四个方向，2 数据并行，3 分片，4 张量并行，5 流水线时间线，6 映射到硬件层级。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)

  if stage == 0 {
    // 一行层，前向向右，反向向左，末尾更新
    let w = 1.5
    let names = ([层 1], [层 2], [层 3], [...], [层 $L$])
    for (k, n) in names.enumerate() {
      let x = k * (w + 0.35)
      rect((x, -0.5), (x + w, 0.5), radius: 0.08, stroke: 1.2pt + ink, fill: luma(243))
      content((x + w / 2, 0), text(size: 8.5pt, n))
    }
    let xe = 4 * (w + 0.35) + w
    // 前向
    line((-0.5, 1.3), (xe + 0.5, 1.3), stroke: 1.4pt + accent, mark: ma)
    content((xe / 2, 1.75), text(fill: accent)[前向：算出每层的输出，一直到损失])
    // 反向
    line((xe + 0.5, -1.3), (-0.5, -1.3), stroke: 1.4pt + accent, mark: ma)
    content((xe / 2, -1.75), text(fill: accent)[反向：沿同一条链把每个参数的偏导送回来])
    // 更新
    content((xe / 2, -2.6), text(size: 8.5pt)[更新：用梯度改一次参数，然后换一批样本重复])

    // 显存账
    let y0 = -5.0
    let unit = 0.68
    let segs = ((2, [参数 2]), (2, [梯度 2]), (12, [优化器状态 12]))
    let x = 0
    for (b, lab) in segs {
      rect((x, y0), (x + b * unit, y0 + 0.8), stroke: 1.2pt + accent,
        fill: accent.lighten(if b == 12 { 85% } else { 60% }))
      content((x + b * unit / 2, y0 + 0.4), text(size: 7.5pt, lab))
      x += b * unit
    }
    content((x / 2, y0 + 1.25), text(size: 8.5pt)[常驻：每个参数 16 字节，与批量无关])
    rect((x + 0.5, y0), (x + 0.5 + 3.6, y0 + 0.8), stroke: (dash: "dashed", thickness: 1.2pt, paint: bad),
      fill: bad.lighten(88%))
    content((x + 0.5 + 1.8, y0 + 0.4), text(size: 8pt, fill: bad)[激活])
    content((x + 0.5 + 1.8, y0 + 1.25), text(size: 8.5pt, fill: bad)[随批量与序列长度涨])
  } else if stage == 1 {
    // 一个训练步是一块：层（深度）× 层内（宽度）× 样本（批量）
    let w = 5.2
    let h = 3.4
    let d = 0.55
    for k in range(3, 0, step: -1) {
      let o = k * d
      rect((o, o), (w + o, h + o), stroke: 1pt + ink.lighten(55%), fill: white)
    }
    rect((0, 0), (w, h), stroke: 1.3pt + ink, fill: luma(248))
    for k in range(1, 4) { line((0, k * h / 4), (w, k * h / 4), stroke: 0.5pt + ink.lighten(60%)) }
    for k in range(1, 4) { line((k * w / 4, 0), (k * w / 4, h), stroke: 0.5pt + ink.lighten(60%)) }
    // 切层：横着一刀
    line((-0.6, h / 2), (w + 2.5, h / 2), stroke: (paint: bad, thickness: 1.5pt, dash: "dashed"))
    content((w + 2.7, h / 2), anchor: "west", text(size: 8pt, fill: bad)[沿层切 \ 流水线并行])
    // 切层内：竖着一刀
    line((w / 2, -0.6), (w / 2, h + 2.4), stroke: (paint: bad, thickness: 1.5pt, dash: "dashed"))
    content((w / 2, -1.05), text(size: 8pt, fill: bad)[沿层内的矩阵切，张量并行])
    // 切样本
    line((w + 3 * d, h + 3 * d - 0.2), (w + 2.6, h + 1.5), stroke: 1.2pt + bad,
      mark: (start: ">", fill: bad, scale: 0.6))
    content((w + 2.7, h + 1.7), anchor: "west", text(size: 8pt, fill: bad)[沿样本切 \ 数据并行])
    // 轴
    content((-0.9, h / 2 + 0.9), anchor: "east", text(size: 8.5pt)[层\ （深度）])
    content((w / 2 - 1.5, h + 3 * d + 0.5), text(size: 8.5pt)[层内（宽度）])
    content((w / 2, -1.95), text(size: 8.5pt)[序列也可以切，办法与切样本类似。每一刀的切口上都必须通信])
  } else if stage == 2 {
    // 数据并行：每张卡一份完整的常驻状态，各算一批样本，末尾把梯度全归约
    let n = 4
    for k in range(n) {
      let x = k * 3.1
      rect((x, 0), (x + 2.5, 2.2), radius: 0.1, stroke: 1.2pt + ink, fill: luma(246))
      content((x + 1.25, 2.55), text(size: 8pt)[卡 #(k + 1)])
      for (j, lab) in ((0, [参数]), (1, [梯度]), (2, [优化器状态])).enumerate() {
        let (i, l) = lab
        rect((x + 0.2, 0.2 + i * 0.65), (x + 2.3, 0.75 + i * 0.65), stroke: 0.9pt + accent,
          fill: accent.lighten(78%))
        content((x + 1.25, 0.475 + i * 0.65), text(size: 7.5pt, l))
      }
      content((x + 1.25, -0.55), text(size: 7.5pt)[样本 #(k + 1)])
    }
    let xe = (n - 1) * 3.1 + 2.5
    line((0, -1.3), (xe, -1.3), stroke: 1.4pt + bad, mark: (start: ">", end: ">", fill: bad, scale: 0.7))
    content((xe / 2, -1.85), text(size: 8.5pt, fill: bad)[每步对梯度做一次全归约，通信量约为参数量的两倍，与批量和卡数都几乎无关])
    content((xe / 2, 3.2), text(size: 8.5pt)[四张卡各有一份完全相同的常驻状态，这是冗余])
  } else if stage == 3 {
    // 分片：常驻的三项按卡切开，用到谁再收集谁
    let n = 4
    let cols = (accent.lighten(55%), accent.lighten(68%), accent.lighten(80%), accent.lighten(88%))
    for k in range(n) {
      let x = k * 3.1
      rect((x, 0), (x + 2.5, 2.2), radius: 0.1, stroke: 1.2pt + ink, fill: luma(246))
      content((x + 1.25, 2.55), text(size: 8pt)[卡 #(k + 1)])
      for i in range(3) {
        rect((x + 0.2, 0.2 + i * 0.65), (x + 2.3, 0.75 + i * 0.65), stroke: 0.6pt + ink.lighten(40%),
          fill: white)
        rect((x + 0.2 + k * 0.525, 0.2 + i * 0.65), (x + 0.2 + (k + 1) * 0.525, 0.75 + i * 0.65),
          stroke: 0.9pt + accent, fill: cols.at(k))
      }
      content((x + 1.25, -0.5), text(size: 7.5pt)[只存四分之一])
      if k == 0 {
        for (i, l) in ([参数], [梯度], [优化器状态]).enumerate() {
          content((x - 0.25, 0.475 + i * 0.65), anchor: "east", text(size: 7.5pt, l))
        }
      }
    }
    let xe = (n - 1) * 3.1 + 2.5
    content((xe / 2, 3.2), text(size: 8.5pt)[常驻的三项按卡切开，每张卡只存自己那一份])
    line((0, -1.2), (xe, -1.2), stroke: 1.4pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.7))
    content((xe / 2, -1.75), text(size: 8.5pt, fill: accent)[算某一层时临时收集这一层的全部参数，算完就扔；显存换来了额外的通信])
  } else if stage == 4 {
    // 张量并行：一层内部切成两半，层尾一次全归约
    let bw = 1.5
    content((-1.9, 1.1), text(size: 8.5pt)[输入\ （每张卡\ 都有整份）])
    rect((-0.7, 0.4), (-0.1, 1.8), stroke: 1.1pt + ink, fill: luma(240))
    for (k, y) in (2.0, 0.0).enumerate() {
      rect((0.8, y), (0.8 + bw, y + 1.4), stroke: 1.1pt + accent, fill: accent.lighten(72%))
      content((0.8 + bw / 2, y + 0.7), text(size: 8pt)[$W_1$ 的\ 第 #(k + 1) 块列])
      rect((3.3, y), (3.3 + bw, y + 1.4), stroke: 1.1pt + accent, fill: accent.lighten(85%))
      content((3.3 + bw / 2, y + 0.7), text(size: 8pt)[$W_2$ 的\ 第 #(k + 1) 块行])
      line((-0.1, 1.1), (0.8, y + 0.7), stroke: 1pt + ink, mark: m)
      line((0.8 + bw, y + 0.7), (3.3, y + 0.7), stroke: 1pt + ink, mark: m)
      line((3.3 + bw, y + 0.7), (6.0, 1.1), stroke: 1pt + ink, mark: m)
      content((0.8 + bw / 2, if k == 0 { y + 1.75 } else { y - 0.45 }), text(size: 7.5pt)[卡 #(k + 1)])
    }
    rect((6.0, 0.4), (7.4, 1.8), radius: 0.1, stroke: 1.3pt + bad, fill: bad.lighten(88%))
    content((6.7, 1.1), text(size: 8pt, fill: bad)[全归约])
    line((7.4, 1.1), (8.2, 1.1), stroke: 1pt + ink, mark: m)
    content((8.35, 1.1), anchor: "west", text(size: 8.5pt)[输出])
    content((3.7, -1.3), text(size: 8.5pt, fill: bad)[先按列切再按行切，中间那一步不必通信，每一层末尾通信一次])
    content((3.7, -2.0), text(size: 8.5pt)[一次的通信量是批量 × 序列长度 × 隐藏维 × 字节数，与模型有多少层无关])
  } else if stage == 5 {
    // 流水线时间线：GPipe 与 1F1B
    let u = 0.62
    let h = 0.5
    let p = 4
    let mb = 4
    let draw-row(y, cells) = {
      for (t, c) in cells.enumerate() {
        let (kind, lab) = c
        if kind == "b" {
          rect((t * u, y), (t * u + u, y + h), stroke: 0.4pt + ink.lighten(70%), fill: luma(238))
        } else {
          rect((t * u, y), (t * u + u, y + h), stroke: 0.7pt + accent,
            fill: if kind == "f" { accent.lighten(58%) } else { accent.lighten(84%) })
          content((t * u + u / 2, y + h / 2), text(size: 6.5pt, lab))
        }
      }
    }
    // GPipe：先把所有微批次前向做完，再做反向
    let gpipe = ()
    for s in range(p) {
      let row = ()
      for t in range(s) { row.push(("b", [])) }
      for i in range(mb) { row.push(("f", [#(i + 1)])) }
      for t in range(2 * (p - 1 - s)) { row.push(("b", [])) }
      for i in range(mb) { row.push(("r", [#(mb - i)])) }
      for t in range(s) { row.push(("b", [])) }
      gpipe.push(row)
    }
    for (s, row) in gpipe.enumerate() {
      draw-row(-s * (h + 0.14), row)
      content((-0.3, -s * (h + 0.14) + h / 2), anchor: "east", text(size: 7.5pt)[阶段 #(s + 1)])
    }
    let W = gpipe.at(0).len() * u
    content((W / 2, 1.0), text(size: 8.5pt)[深色是前向，浅色是反向，灰色是没事可做的气泡])
    content((W / 2, -p * (h + 0.14) - 0.45),
      text(size: 8.5pt, fill: bad)[气泡占的比例是 $(p - 1) \/ (m + p - 1)$：阶段数 $p$ 越多越糟，微批次数 $m$ 越多越好])
    content((W / 2, -p * (h + 0.14) - 1.1),
      text(size: 8.5pt)[图中 $p = 4$、$m = 4$，气泡占四成多；把 $m$ 加到 32，气泡降到不足一成])
  } else if stage == 6 {
    // 带宽的层级，以及每一层放哪一种切法
    let rows = (
      (10.4, [一张卡的显存], [约 3.4 TB/s], [整块放得下的东西不必通信], accent.lighten(55%)),
      (7.0, [节点内的八张卡], [约 450 GB/s 每卡每向], [张量并行与序列并行：每一层通信两次], accent.lighten(72%)),
      (4.2, [节点之间的网络], [约 50 GB/s 每卡], [流水线并行：每个阶段边界传一份激活], accent.lighten(86%)),
      (3.4, [整个集群], [更低一档], [数据并行：每步一次，可与反向重叠], luma(238)),
    )
    for (i, r) in rows.enumerate() {
      let (w, name, bw, use, col) = r
      let y = -i * 1.5
      rect((0, y), (w, y + 1.05), radius: 0.08, stroke: 1.1pt + ink, fill: col)
      content((w / 2, y + 0.72), text(size: 8.5pt, name))
      content((w / 2, y + 0.32), text(size: 8pt, bw))
      content((10.9, y + 0.52), anchor: "west", text(size: 8.5pt, fill: accent, use))
    }
    content((8.0, -5.4), text(size: 8.5pt)[每往下一级，带宽降一个数量级。通信越频繁的切法，必须放在越靠上的一级])
  }
})
