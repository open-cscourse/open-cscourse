// load/store 队列与 store 到 load 的前递。蓝色是这一步新加的 store 队列、比较与优先选择、前递通路。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.6cm, {
  import draw: *
  let small(b) = text(size: 6pt, b)
  let sw = 1.2pt + accent
  let arrow = (end: ">", fill: accent, scale: 0.6)
  let garrow = (end: ">", fill: luma(150), scale: 0.6)
  let H = 1.3
  // 列边界：seq、地址、数据、有效位、比较结果
  let xs = (10.8, 12.7, 15.0, 17.3, 19.8, 25.0)
  content((10.8, 0.9), text(size: 7.5pt, weight: "bold", fill: luma(110))[store 队列，最老在上], anchor: "west")
  rect((xs.at(0), 0), (xs.at(5), -1.0), fill: accent.lighten(85%), stroke: sw)
  for (i, h) in ([seq], [地址], [数据], [有效位], [与 load 比较]).enumerate() {
    content(((xs.at(i) + xs.at(i + 1)) / 2, -0.5), small(h))
  }
  let rows = (
    ([3], [96], [5], [1], [不匹配], 0),
    ([6], [100], [7], [1], [匹配], 1),
    ([8], [100], [9], [1], [匹配，最年轻], 2),
    ([12], [100], [4], [1], [更年轻的 sw，被忽略], 3),
  )
  for (k, r) in rows.enumerate() {
    let y = -1.0 - k * H
    let g = r.at(5) == 3
    let c = if g { luma(130) } else { ink }
    rect((xs.at(0), y), (xs.at(5), y - H), fill: if g { luma(235) } else if r.at(5) == 2 { accent.lighten(65%) } else { white }, stroke: if g { 0.8pt + luma(160) } else { sw })
    for i in range(5) { content(((xs.at(i) + xs.at(i + 1)) / 2, y - H / 2), text(fill: if i == 4 and not g and r.at(5) > 0 { accent } else { c }, size: if i == 4 { 6.5pt } else { 7.5pt }, r.at(i))) }
    // 比较器
    let cy = y - H / 2
    circle((9.6, cy), radius: 0.5, stroke: if g { 0.8pt + luma(160) } else { sw }, fill: if g { luma(245) } else { white })
    content((9.6, cy), text(size: 6pt, fill: c)[=?])
    line((10.1, cy), (xs.at(0), cy), stroke: if g { 0.8pt + luma(160) } else { sw })
    line((7.6, cy), (9.1, cy), stroke: if g { 0.8pt + luma(160) } else { sw }, mark: if g { garrow } else { arrow })
  }
  for i in (1, 2, 3, 4) { line((xs.at(i), -1.0), (xs.at(i), -1.0 - 4 * H), stroke: 0.5pt + accent) }
  // load
  rect((0, -2.4), (6.4, -5.2), radius: 0.12, stroke: 0.8pt + ink, fill: luma(245))
  content((3.2, -3.8), align(center)[*load*\ seq 10\ lw x3,100(x0)\ 地址 100])
  // 地址总线
  line((6.4, -3.8), (7.6, -3.8), stroke: sw)
  circle((7.6, -3.8), radius: 0.07, fill: accent, stroke: none)
  line((7.6, -1.65), (7.6, -5.45), stroke: sw)
  // 优先选择
  rect((26.0, -2.3), (29.3, -5.0), radius: 0.12, stroke: sw, fill: accent.lighten(88%))
  content((27.65, -3.65), align(center, small[优先选择\ 最年轻的\ 匹配项]))
  line((xs.at(5), -2.95), (26.0, -2.95), stroke: sw, mark: arrow)
  line((xs.at(5), -4.25), (26.0, -4.25), stroke: 2.0pt + accent, mark: arrow)
  // 前递通路
  line((27.65, -2.3), (27.65, 1.9), (3.2, 1.9), (3.2, -2.4), stroke: 2.0pt + accent, mark: arrow)
  content((15.4, 1.9), text(size: 6.5pt, fill: accent)[前递数据 9，不再访问数据缓存或内存], anchor: "south", padding: 0.1)
  // 内存与备用路径
  rect((0, -9.0), (6.4, -10.4), radius: 0.12, stroke: 0.8pt + ink, fill: luma(235))
  content((3.2, -9.7), [数据存储器])
  line((3.2, -5.2), (3.2, -9.0), stroke: (paint: luma(150), thickness: 0.8pt, dash: "dashed"), mark: garrow)
  content((3.5, -7.1), text(size: 6pt, fill: luma(120))[没有任何匹配时才读内存], anchor: "west")
  // 规则
  content((9.0, -7.6), box(width: 9.6cm, align(left)[
    lw 要发射，必须所有比它老的 sw 地址都已算出，即有效位全为 1。

    sw 提交时才从队头写入内存。

    只与比 load 老的项比较，更年轻的 sw 不参与。
  ]), anchor: "north-west")
})
