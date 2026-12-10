// 按路划分：每个核只能替换分给它的那几路，命中则可以发生在任何一路。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 6.4), (4.6, 8.6), [核 0])
  unit(draw, (15.4, 6.4), (20.0, 8.6), [核 1])
  content((10, 5.6), text(weight: "bold")[共享的末级缓存，每组 8 路], anchor: "center")
  for r in range(3) {
    for i in range(8) {
      let c0 = i < 6
      rect((3.0 + i * 1.7, 3.6 - r * 1.1), (4.6 + i * 1.7, 4.5 - r * 1.1), stroke: 0.8pt + if c0 { ink } else { accent },
        fill: if c0 { grey } else { accent.lighten(75%) })
    }
  }
  for i in range(8) { content((3.8 + i * 1.7, 0.7), small[路 #i]) }
  // 范围标注
  line((3.0, 0.2), (12.8, 0.2), stroke: 1pt + ink)
  content((7.9, -0.1), small[核 0 的 6 路，共 192 KiB], anchor: "north")
  line((13.0, 0.2), (16.4, 0.2), stroke: w)
  content((14.7, -0.1), text(size: 6.5pt, fill: accent)[核 1 的 2 路], anchor: "north")
  line((2.3, 6.4), (2.3, 5.2), (5.5, 5.2), (5.5, 4.6), stroke: 1pt + ink, mark: arrow(ink))
  line((17.7, 6.4), (17.7, 5.2), (15.0, 5.2), (15.0, 4.6), stroke: w, mark: arrow(accent))
  content((2.9, 5.5), small[只能替换这 6 路], anchor: "west")
  content((17.5, 5.5), text(size: 6.5pt, fill: accent)[只能替换这 2 路], anchor: "east")
})
