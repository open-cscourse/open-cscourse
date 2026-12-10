// 屋顶线：时间由最紧的那项资源决定。stage 0 屋顶线，1 几种程序的位置，2 屋顶下的几层天花板，
// 3 依赖链与多个累加器，4 剖析结果与局部优化的收益。
// 假想的机器：16 核，峰值约 1536 GFLOP/s（双精度），内存带宽 100 GB/s，平衡点约 15 FLOP/B。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let am(c) = (end: ">", fill: c, scale: 0.7)
#let peak = 1536
#let bw = 100
// 对数坐标：横轴 log2(I) 从 -6 到 7，纵轴 log2(P) 从 -1 到 11
#let X(i) = (calc.log(i, base: 2) + 6) * 0.95
#let Y(p) = (calc.log(p, base: 2) + 1) * 0.5
#let pt(i, p) = (X(i), Y(p))
#let axes() = {
  import draw: *
  line(pt(1 / 64, 0.5), pt(128, 0.5), stroke: 0.9pt + ink, mark: am(ink))
  line(pt(1 / 64, 0.5), pt(1 / 64, 2048 * 1.6), stroke: 0.9pt + ink, mark: am(ink))
  for (i, l) in ((1 / 32, [1/32]), (1 / 8, [1/8]), (0.5, [1/2]), (2, [2]), (8, [8]), (32, [32]), (128 / 1.0001, [128])) {
    line(pt(i, 0.5), (X(i), Y(0.5) - 0.12), stroke: 0.8pt + ink)
    content((X(i), Y(0.5) - 0.45), text(size: 7.5pt, l))
  }
  for (p, l) in ((1, [1]), (8, [8]), (64, [64]), (512, [512])) {
    line(pt(1 / 64, p), (X(1 / 64) - 0.12, Y(p)), stroke: 0.8pt + ink)
    content((X(1 / 64) - 0.25, Y(p)), anchor: "east", text(size: 7.5pt, l))
  }
  content((X(1), Y(0.5) - 1.1), text(size: 8pt)[计算强度，FLOP/B（对数坐标）])
  content((X(1 / 64) - 1.9, Y(48)), angle: 90deg, text(size: 8pt)[GFLOP/s（对数坐标）])
}
#let roof(c: accent, th: 1.8pt) = {
  import draw: *
  let ridge = peak / bw
  line(pt(1 / 64, bw / 64), pt(ridge, peak), pt(128, peak), stroke: th + c)
}
#canvas(length: if stage <= 2 { 0.62cm } else { 0.8cm }, {
  import draw: *
  if stage in (0, 1, 2) { axes() }
  if stage == 0 {
    let ridge = peak / bw
    // 两个区域
    line(pt(ridge, 0.5), pt(ridge, peak), stroke: (paint: ink.lighten(40%), thickness: 0.8pt, dash: "dashed"))
    roof()
    content(pt(0.6, 0.9), text(size: 8.5pt, fill: accent)[带宽受限])
    content(pt(48, 0.9), text(size: 8.5pt, fill: accent)[算力受限])
    content((X(1 / 2) - 0.2, Y(50) + 0.45), anchor: "south", angle: 27.8deg, text(size: 8pt)[斜线是带宽乘以计算强度])
    content((X(24), Y(peak) + 0.3), anchor: "south", text(size: 8pt)[平顶是峰值算力，约 1.5 TFLOP/s])
    content((X(ridge) - 0.15, Y(4)), anchor: "east", text(size: 8pt)[平衡点约 15 FLOP/B])
  } else if stage == 1 {
    roof(c: accent.lighten(30%), th: 1.4pt)
    let ks = ((1 / 24, [向量加], "south"), (0.25, [按行遍历的朴素矩阵乘], "south"),
              (32, [分块矩阵乘], "south"))
    // 列访问的朴素矩阵乘：每取一个 8 字节的数要搬一整条 64 字节的缓存行
    let col = (2 / 64, [按列遍历], "north")
    for (i, l, a) in ks + (col,) {
      let p = calc.min(peak, bw * i)
      circle(pt(i, p), radius: 0.17, fill: if l == [按列遍历] { bad } else { accent }, stroke: none)
    }
    content((X(1 / 24) + 0.3, Y(bw / 24) - 0.05), anchor: "north-west", text(size: 7.5pt)[向量加 1/24])
    content((X(2 / 64) + 0.25, Y(bw * 2 / 64) - 0.7), anchor: "north-west", text(size: 7.5pt, fill: bad)[按列遍历的朴素矩阵乘 1/32])
    content((X(0.25) + 0.25, Y(25) - 0.15), anchor: "north-west", text(size: 7.5pt)[按行遍历的朴素矩阵乘 1/4])
    content((X(32), Y(peak) - 0.45), anchor: "north", text(size: 7.5pt)[分块矩阵乘 32])
    bezier((X(0.25) + 0.3, Y(25) - 1.3), (X(32) - 0.2, Y(peak) - 1.0), (X(6), Y(25) - 1.3), stroke: 1.2pt + accent, mark: am(accent))
    content((X(2), Y(25) - 1.45), anchor: "north", text(size: 8pt, fill: accent)[分块让点向右移])
  } else if stage == 2 {
    roof(c: accent.lighten(30%), th: 1.4pt)
    let ceils = ((96, [单核，SIMD]), (12, [单核，标量，多个累加器]), (1.5, [单核，标量，一条依赖链]))
    for (p, l) in ceils {
      line(pt(calc.max(1 / 64, p / bw), p), pt(128, p), stroke: (paint: ink, thickness: 1.1pt, dash: "dashed"))
      content((X(128) + 0.1, Y(p)), anchor: "west", text(size: 7.5pt, l))
    }
    content((X(128) + 0.1, Y(peak)), anchor: "west", text(size: 7.5pt, fill: accent)[16 核，SIMD])
    line((X(48), Y(1.5) + 0.15), (X(48), Y(peak) - 0.15), stroke: 1.3pt + accent, mark: am(accent))
    content((X(48) - 0.15, Y(24)), anchor: "east", text(size: 8pt, fill: accent)[相差约 1000 倍])
  } else if stage == 3 {
    // 加法器延迟 4 个周期，每个周期可以接收一条新的加法
    let w = 0.75
    let row(y, s, lab, c) = {
      rect((s * w, y), ((s + 4) * w - 0.06, y + 0.55), radius: 0.08, fill: c.lighten(75%), stroke: 1pt + c)
      content(((s + 2) * w, y + 0.27), text(size: 7.5pt, fill: c, lab))
    }
    content((-0.3, 3.1), anchor: "east", text(size: 8.5pt, weight: "bold")[一个累加器])
    for (k, s) in (0, 4, 8).enumerate() { row(2.8, s, [s += a#sub[#k]b#sub[#k]], bad) }
    content((12 * w + 0.2, 3.1), anchor: "west", text(size: 8pt, fill: bad)[每 4 个周期完成一次])
    content((-0.3, 0.6), anchor: "east", text(size: 8.5pt, weight: "bold")[四个累加器])
    for r in range(4) {
      for (j, s) in (r, r + 4, r + 8).enumerate() {
        if s + 4 <= 13 { row(1.8 - r * 0.7, s, [s#sub[#r] += a#sub[#(r + 4 * j)]b#sub[#(r + 4 * j)]], accent) }
      }
    }
    content((12 * w + 0.2, 0.6), anchor: "west", text(size: 8pt, fill: accent)[每个周期完成一次])
    line((0, -1.1), (13 * w, -1.1), stroke: 0.8pt + ink, mark: am(ink))
    for c in range(13) { content((c * w + w / 2, -1.45), text(size: 7pt)[#c]) }
    content((13 * w + 0.2, -1.1), anchor: "west", text(size: 8pt)[周期])
  } else if stage == 4 {
    // 剖析出的时间分布，以及两种优化的收益
    let u = 0.11
    let bar(y, parts, title, note) = {
      content((-0.3, y + 0.3), anchor: "east", text(size: 8.5pt, weight: "bold", title))
      let x = 0
      for (v, l, c) in parts {
        rect((x * u, y), ((x + v) * u, y + 0.6), fill: c, stroke: 0.8pt + white)
        if v >= 8 { content(((x + v / 2) * u, y + 0.3), text(size: 7.5pt, fill: white, l)) }
        x += v
      }
      content((x * u + 0.2, y + 0.3), anchor: "west", text(size: 8pt, note))
    }
    let f = accent
    let g = accent.lighten(35%)
    let o = luma(150)
    bar(2.4, ((60, [f 占 60%], f), (30, [g 占 30%], g), (10, [其他], o)), [优化前], [100])
    bar(1.2, ((60, [f], f), (3, [], g), (10, [其他], o)), [g 快 10 倍], [73，快 1.37 倍])
    bar(0.0, ((30, [f], f), (30, [g], g), (10, [其他], o)), [f 快 2 倍], [70，快 1.43 倍])
    content((50 * u, -0.6), text(size: 8pt, fill: accent)[收益取决于被优化的部分原来占多少时间])
  }
})
