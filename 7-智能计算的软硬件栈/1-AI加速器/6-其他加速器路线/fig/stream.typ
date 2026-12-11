// 同一段注意力在核函数模型与流式执行下的差别，以及不同瓦片在相邻阶段上的重叠。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let names = ([$Q K^T$], [softmax], [$times V$])
  content((0, 4.9), anchor: "west", small[核函数模型])
  for i in range(3) {
    rect((i * 2.2, 4.1), (i * 2.2 + 1.3, 4.6), radius: 0.08,
      fill: luma(238), stroke: 0.6pt + ink)
    content((i * 2.2 + 0.65, 4.35), text(size: 5.5pt, names.at(i)))
  }
  rect((0, 3.0), (5.7, 3.4), radius: 0.06, fill: luma(225), stroke: 0.6pt + ink)
  content((2.85, 3.2), text(size: 5.5pt)[片外存储，中间矩阵在这里往返一次])
  for i in range(3) {
    let c = i * 2.2 + 0.65
    if i < 2 { line((c + 0.28, 4.1), (c + 0.28, 3.4), stroke: 0.7pt + warn, mark: arrow(warn)) }
    if i > 0 { line((c - 0.28, 3.4), (c - 0.28, 4.1), stroke: 0.7pt + warn, mark: arrow(warn)) }
  }
  content((0, 2.55), anchor: "west", small[流式执行])
  for i in range(3) {
    rect((i * 2.2, 1.75), (i * 2.2 + 1.3, 2.25), radius: 0.08,
      fill: accent.lighten(80%), stroke: 0.8pt + accent)
    content((i * 2.2 + 0.65, 2.0), text(size: 5.5pt, names.at(i)))
    if i < 2 {
      line((i * 2.2 + 1.3, 2.0), (i * 2.2 + 2.2, 2.0), stroke: 1pt + accent, mark: arrow(accent))
      content((i * 2.2 + 1.75, 2.12), anchor: "south",
        text(size: 5pt, fill: accent.darken(20%))[队列])
    }
  }
  line((0, 0.45), (5.7, 0.45), stroke: 0.6pt + ink, mark: arrow(ink))
  content((5.7, 0.3), anchor: "north-east", text(size: 5pt)[时间])
  for t in range(3) {
    content((-0.1, 1.42 - t * 0.33), anchor: "east", text(size: 5pt)[瓦片 #t])
    for i in range(3) {
      rect(((i + t) * 0.72, 1.3 - t * 0.33), ((i + t) * 0.72 + 0.66, 1.54 - t * 0.33),
        radius: 0.04, fill: accent.lighten((88 - i * 12) * 1%), stroke: 0.4pt + accent)
    }
  }
})
