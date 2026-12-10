// 第 0 步：两个核各有私有的写回缓存，共享总线和主存。核 1 写入之后，核 0 仍然读到旧值。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let cache(x, body, new: false) = {
    rect((x, 4.2), (x + 7, 6.6), radius: 0.15, stroke: 1pt + ink, fill: grey)
    content((x + 3.5, 6.1), small[私有缓存])
    rect((x + 1.2, 4.5), (x + 5.8, 5.5), stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(80%) } else { white })
    content((x + 3.5, 5.0), body)
  }
  unit(draw, (0, 8.4), (7, 10), [核 0])
  unit(draw, (11, 8.4), (18, 10), [核 1])
  cache(0, [x = 0])
  cache(11, [x = 7（脏）], new: true)
  line((3.5, 8.4), (3.5, 6.6), stroke: 0.9pt + ink, mark: arrow(ink))
  line((14.5, 8.4), (14.5, 6.6), stroke: w, mark: arrow(accent))
  content((14.7, 7.5), text(size: 6.5pt, fill: accent)[写入 7], anchor: "west")
  content((3.7, 7.5), small[读 x，命中，得到 0], anchor: "west")
  // 总线和主存
  busline(draw, (1.5, 2.4), (16.5, 2.4))
  line((3.5, 4.2), (3.5, 2.4), stroke: 0.9pt + ink)
  line((14.5, 4.2), (14.5, 2.4), stroke: 0.9pt + ink)
  content((17.3, 2.4), small[总线], anchor: "west")
  line((9, 2.4), (9, 1.4), stroke: 0.9pt + ink)
  unit(draw, (6.4, -0.4), (11.6, 1.4), [主存中 x = 0])
})
