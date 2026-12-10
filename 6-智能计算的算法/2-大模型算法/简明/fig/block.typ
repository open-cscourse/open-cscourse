// 一个 Transformer 块。stage 0 块的两件事，1 因果矩阵与两项代价，2 键值缓存，3 缩放定律，4 省钱的三件事，5 后训练与 LoRA。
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
    let xs = range(5).map(k => k * 1.9)
    // 词元
    for (k, x) in xs.enumerate() {
      rect((x, 0), (x + 1.0, 0.9), radius: 0.08, stroke: 1.1pt + ink, fill: luma(245))
      content((x + 0.5, -0.45), text(size: 7.5pt)[词元 #(k + 1)])
      line((x + 0.5, 0.9), (x + 0.5, 1.5), stroke: 1.1pt + ink, mark: m)
    }
    // 注意力带
    rect((-0.5, 1.5), (9.1, 3.1), radius: 0.15, stroke: 1.2pt + accent, fill: accent.lighten(92%))
    for (k, x) in xs.enumerate() { circle((x + 0.5, 1.95), radius: 0.13, fill: accent, stroke: none) }
    for i in range(5) { for j in range(i) {
      let a = (xs.at(j) + 0.5, 1.95)
      let b = (xs.at(i) + 0.5, 1.95)
      bezier(a, b, ((a.at(0) + b.at(0)) / 2, 1.95 + 0.33 * (i - j)),
        stroke: 0.9pt + accent, mark: (end: ">", fill: accent, scale: 0.5))
    } }
    content((-0.9, 2.3), anchor: "east", text(fill: accent)[注意力])
    content((9.5, 2.3), anchor: "west", text(size: 8pt, fill: accent)[每个词元按相关程度读取它前面的词元])
    // 前馈
    for (k, x) in xs.enumerate() {
      line((x + 0.5, 3.1), (x + 0.5, 3.7), stroke: 1.1pt + ink, mark: m)
      rect((x, 3.7), (x + 1.0, 4.6), radius: 0.08, stroke: 1.1pt + ink, fill: luma(240))
      content((x + 0.5, 4.15), text(size: 7.5pt)[前馈])
      line((x + 0.5, 4.6), (x + 0.5, 5.2), stroke: 1.1pt + ink, mark: m)
    }
    content((-0.9, 4.15), anchor: "east", [前馈])
    content((9.5, 4.15), anchor: "west", text(size: 8pt)[每个词元各自加工，位置之间不通气])
    content((4.3, 5.6), text(size: 8.5pt)[这样的一块重复 $N$ 层])
  } else if stage == 1 {
    // 因果注意力矩阵
    let n = 7
    let c = 0.52
    for i in range(n) { for j in range(n) {
      rect((j * c, -i * c), ((j + 1) * c, -(i + 1) * c),
        fill: if j <= i { accent.lighten(55%) } else { white }, stroke: 0.5pt + luma(190))
    } }
    content((n * c / 2, 0.75), text(size: 8pt)[它能看到的词元])
    line((0, 0.4), (n * c, 0.4), stroke: 1pt + ink, mark: m)
    content((-0.45, -n * c / 2), anchor: "east", text(size: 8pt)[正在算\ 的词元])
    line((-0.3, 0), (-0.3, -n * c), stroke: 1pt + ink, mark: m)
    content((n * c / 2, -n * c - 0.75), text(size: 8pt)[掩掉右上角，词元看不到自己的后面])
    // 两项代价
    let bx = 6.4
    let bl = 5.6
    let rows = ((4096, "4K"), (32768, "32K"), (131072, "128K"))
    for (k, r) in rows.enumerate() {
      let (L, lab) = r
      let f = L / (6.0 * 4096)
      let w = bl * f / (1 + f)
      let y = -k * 1.15
      content((bx - 0.3, y - 0.3), anchor: "east", text(size: 8pt)[上下文 #lab])
      rect((bx, y), (bx + bl - w, y - 0.6), stroke: 0.8pt + ink, fill: luma(225))
      rect((bx + bl - w, y), (bx + bl, y - 0.6), stroke: 0.8pt + accent, fill: accent.lighten(55%))
      content((bx + bl + 0.25, y - 0.3), anchor: "west",
        text(size: 7.5pt, fill: accent)[#calc.round(100 * f / (1 + f))%])
    }
    rect((bx + 0.1, -3.45), (bx + 0.5, -3.75), stroke: 0.8pt + ink, fill: luma(225))
    content((bx + 0.7, -3.6), anchor: "west", text(size: 8pt)[线性层，正比于 $d^2$])
    rect((bx + 3.2, -3.45), (bx + 3.6, -3.75), stroke: 0.8pt + accent, fill: accent.lighten(55%))
    content((bx + 3.8, -3.6), anchor: "west", text(size: 8pt, fill: accent)[注意力，正比于 $L^2$])
    content((bx + 2.8, -4.4), text(size: 8pt)[两项在 $L = 6 d$ 时相等，$d = 4096$ 时约为 24000])
  } else if stage == 2 {
    // 预填充
    content((2.4, 2.9), text(size: 8.5pt)[预填充时整条提示一次算完])
    for k in range(6) {
      rect((k * 0.9, 0), (k * 0.9 + 0.7, 0.7), radius: 0.06, stroke: 1pt + ink, fill: luma(245))
      line((k * 0.9 + 0.35, 0.7), (k * 0.9 + 0.35, 1.35), stroke: 1pt + ink, mark: m)
    }
    rect((-0.2, 1.35), (5.3, 2.25), radius: 0.12, stroke: 1.2pt + ink, fill: luma(235))
    content((2.55, 1.8), text(size: 8pt)[大矩阵乘，受算力限制])
    content((2.55, -0.6), text(size: 7.5pt)[顺带把每个词元的键和值存进缓存])
    // 解码
    let dx = 7.6
    content((dx + 3.3, 2.9), text(size: 8.5pt)[解码时每步只新增一个词元])
    for k in range(7) {
      rect((dx + k * 0.9, 0), (dx + k * 0.9 + 0.7, 0.7), radius: 0.06, stroke: 1pt + ink, fill: luma(235))
    }
    rect((dx + 6.3, 0), (dx + 7.0, 0.7), radius: 0.06, stroke: 1.2pt + accent, fill: accent.lighten(60%))
    content((dx + 3.0, -0.6), text(size: 7.5pt)[已经存下的键值缓存])
    content((dx + 6.65, -0.6), text(size: 7.5pt, fill: accent)[新的])
    rect((dx + 0.9, 1.5), (dx + 6.1, 2.4), radius: 0.12, stroke: 1.2pt + accent, fill: accent.lighten(88%))
    content((dx + 3.5, 1.95), text(size: 8pt, fill: accent)[读一遍全部权重，受带宽限制])
    line((dx + 3.5, 1.5), (dx + 3.5, 0.8), stroke: 1.1pt + accent, mark: ma)
  } else if stage == 3 {
    // 幂律
    line((0, 3.4), (0, 0), (5.2, 0), stroke: 1pt + ink)
    content((-0.35, 1.7), anchor: "east", text(size: 8pt)[损失\ （对数）])
    content((2.6, -0.6), text(size: 8pt)[训练算力（对数）])
    line((0.5, 2.95), (4.8, 0.5), stroke: 1.4pt + accent)
    for p in ((0.5, 2.95), (1.6, 2.32), (2.8, 1.63), (4.8, 0.5)) {
      circle(p, radius: 0.11, fill: accent, stroke: none)
    }
    content((3.7, 2.8), text(size: 7.5pt)[算力每涨十倍，\ 损失按固定比例下降])
    // 固定算力下的最优配置
    let ox = 8.0
    line((ox, 3.4), (ox, 0), (ox + 5.2, 0), stroke: 1pt + ink)
    content((ox - 0.35, 1.7), anchor: "east", text(size: 8pt)[最终\ 损失])
    content((ox + 2.6, -0.6), text(size: 8pt)[参数量（算力预算固定）])
    bezier((ox + 0.5, 3.3), (ox + 2.6, 1.6), (ox + 1.4, 1.8), stroke: 1.4pt + accent)
    bezier((ox + 2.6, 1.6), (ox + 4.8, 3.3), (ox + 3.8, 1.8), stroke: 1.4pt + accent)
    circle((ox + 2.6, 1.6), radius: 0.12, fill: bad, stroke: none)
    line((ox + 2.6, 1.42), (ox + 2.6, 1.15), stroke: 1pt + bad)
    content((ox + 2.6, 0.85), text(size: 8pt, fill: bad)[最优配置])
  } else if stage == 4 {
    // 分组查询注意力
    content((1.5, 3.6), text(size: 8.5pt)[共享键值])
    for k in range(8) {
      circle((0.3, 3.0 - k * 0.42), radius: 0.15, fill: ink, stroke: none)
      line((0.5, 3.0 - k * 0.42), (2.5, if k < 4 { 2.37 } else { 0.69 }), stroke: 0.6pt + luma(160))
    }
    for y in (2.37, 0.69) { circle((2.7, y), radius: 0.22, fill: accent, stroke: none) }
    content((0.3, -0.35), text(size: 7.5pt)[查询头])
    content((2.7, -0.35), text(size: 7.5pt, fill: accent)[键值头])
    content((1.5, -1.1), text(size: 7.5pt)[几个查询头共用一组键值，\ 缓存按比例缩小])
    // 滑动窗口
    let sx = 5.2
    content((sx + 1.8, 3.6), text(size: 8.5pt)[只看最近的几个])
    let n = 7
    let c = 0.5
    for i in range(n) { for j in range(n) {
      rect((sx + j * c, 3.1 - i * c), (sx + (j + 1) * c, 3.1 - (i + 1) * c),
        fill: if j <= i and i - j < 3 { accent.lighten(55%) } else { white }, stroke: 0.5pt + luma(190))
    } }
    content((sx + 1.8, -1.1), text(size: 7.5pt)[代价从正比于 $L^2$ \ 降到正比于 $L$])
    // 混合专家
    let ex = 10.2
    content((ex + 2.2, 3.6), text(size: 8.5pt)[只过两个专家])
    for k in range(8) {
      let hot = k == 2 or k == 5
      rect((ex + k * 0.55, 2.4), (ex + k * 0.55 + 0.42, 3.1), radius: 0.05,
        stroke: 0.9pt + (if hot { accent } else { luma(170) }),
        fill: if hot { accent.lighten(55%) } else { white })
      if hot { line((ex + k * 0.55 + 0.21, 1.9), (ex + k * 0.55 + 0.21, 2.35), stroke: 1pt + accent, mark: ma) }
    }
    rect((ex + 1.4, 1.2), (ex + 3.0, 1.9), radius: 0.08, stroke: 1.1pt + ink, fill: luma(240))
    content((ex + 2.2, 1.55), text(size: 7.5pt)[路由])
    line((ex + 2.2, 0.6), (ex + 2.2, 1.15), stroke: 1pt + ink, mark: m)
    rect((ex + 1.75, -0.1), (ex + 2.65, 0.6), radius: 0.06, stroke: 1pt + ink, fill: luma(245))
    content((ex + 2.2, 0.25), text(size: 7.5pt)[词元])
    content((ex + 2.2, -1.1), text(size: 7.5pt)[参数涨几倍，\ 每个词元的计算不变])
  } else if stage == 5 {
    let labs = ([预训练], [监督微调], [强化学习与对齐])
    let subs = (
      [万亿级词元的原始文本\ 占全部训练算力的九成以上],
      [几万到几十万条\ 指令与回答],
      [按人的偏好或自动判分\ 继续调整同一个网络],
    )
    for (k, l) in labs.enumerate() {
      let x = k * 4.6
      rect((x, 1.4), (x + 3.6, 2.5), radius: 0.12, stroke: 1.2pt + accent, fill: accent.lighten(90%))
      content((x + 1.8, 1.95), text(fill: accent, l))
      content((x + 1.8, 0.55), text(size: 7.5pt, subs.at(k)))
      if k < 2 { line((x + 3.6, 1.95), (x + 4.6, 1.95), stroke: 1.3pt + ink, mark: m) }
    }
    content((5.8, 3.2), text(size: 8.5pt)[三步用的是同一个网络，换的是数据和目标])
    // LoRA
    line((-0.6, -0.6), (12.2, -0.6), stroke: 0.6pt + luma(200))
    rect((1.4, -4.0), (4.0, -1.4), stroke: 1.2pt + ink, fill: luma(235))
    content((2.7, -2.7), text(size: 8pt)[原权重（冻结）])
    content((4.7, -2.7), text(size: 11pt)[$+$])
    rect((5.4, -4.0), (5.9, -1.4), stroke: 1.1pt + accent, fill: accent.lighten(60%))
    content((6.3, -2.7), text(size: 11pt)[$times$])
    rect((6.7, -2.0), (9.3, -1.4), stroke: 1.1pt + accent, fill: accent.lighten(60%))
    content((7.0, -4.6), text(size: 8pt, fill: accent)[只训练这两个窄矩阵])
    content((7.6, -3.0), anchor: "west", text(size: 8pt)[$d = 4096$、秩 $r = 8$ 时，\ 两者合计约为原矩阵的 $0.4%$])
  }
})
