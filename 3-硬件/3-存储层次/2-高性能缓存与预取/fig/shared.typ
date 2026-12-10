// 多核共享的末级缓存：各核有私有的 L1，末级缓存按最近使用的先后统一替换，不区分块属于哪个核。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 7.0), (4.6, 9.2), [核 0\ #small[反复扫描 160 KiB]])
  unit(draw, (0, 4.2), (4.6, 5.6), [私有 L1])
  unit(draw, (15.4, 7.0), (20.0, 9.2), [核 1\ #small[一次扫过 1280 KiB]], new: true)
  unit(draw, (15.4, 4.2), (20.0, 5.6), [私有 L1], new: true)
  line((2.3, 7.0), (2.3, 5.6), stroke: 1pt + ink, mark: arrow(ink))
  line((17.7, 7.0), (17.7, 5.6), stroke: w, mark: arrow(accent))
  // 共享的末级缓存：同一组里的 8 路
  rect((3.2, -2.0), (16.8, 2.6), radius: 0.15, stroke: 1pt + ink, fill: grey)
  content((10, 2.2), text(weight: "bold")[共享的末级缓存（同一组的 8 路）], anchor: "center")
  for i in range(8) {
    let mine = i < 3
    rect((3.8 + i * 1.6, -0.4), (5.2 + i * 1.6, 0.8), stroke: 0.8pt + if mine { ink } else { accent },
      fill: if mine { white } else { accent.lighten(75%) })
    content((4.5 + i * 1.6, 0.2), small[#if mine [核 0] else [核 1]])
  }
  line((2.3, 4.2), (2.3, 3.2), (6.0, 3.2), (6.0, 2.6), stroke: 1pt + ink, mark: arrow(ink))
  line((17.7, 4.2), (17.7, 3.2), (14.0, 3.2), (14.0, 2.6), stroke: w, mark: arrow(accent))
  content((10, -1.4), text(size: 6.5pt, fill: accent)[核 1 的块没有复用，却不断插入，把核 0 马上要用的块按最近使用的先后挤出去], anchor: "center")
})
