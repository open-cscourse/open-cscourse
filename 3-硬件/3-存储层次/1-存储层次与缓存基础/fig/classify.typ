// 第 5 步：缺失分类。依次回答三个问题，把每次缺失归入强制、冲突或容量缺失。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.1pt + accent
  let q(y, body, new: true) = unit(draw, (0, y), (8.4, y + 1.2), body, new: new)
  let out(y, body, c) = {
    rect((12.2, y), (17.6, y + 1.2), radius: 0.12, stroke: 1.1pt + c, fill: c.lighten(88%))
    content((14.9, y + 0.6), text(fill: c, weight: "bold", body))
  }
  q(8.4, [这次访问在缓存里命中吗？], new: false)
  q(4.2, [这个块以前被访问过吗？])
  q(0, [同样容量的全相联 LRU 缓存里命中吗？])
  line((4.2, 8.4), (4.2, 5.4), stroke: w, mark: arrow(accent))
  line((4.2, 4.2), (4.2, 1.2), stroke: w, mark: arrow(accent))
  content((4.4, 6.9), text(size: 6.5pt, fill: accent)[否，缺失], anchor: "west")
  content((4.4, 2.7), text(size: 6.5pt, fill: accent)[是], anchor: "west")
  line((8.4, 9.0), (12.2, 9.0), stroke: 1pt + ink, mark: arrow(ink))
  content((10.3, 9.0), small[是], anchor: "south", padding: 0.08)
  rect((12.2, 8.4), (17.6, 9.6), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((14.9, 9.0), [命中])
  line((8.4, 4.8), (12.2, 4.8), stroke: w, mark: arrow(accent))
  content((10.3, 4.8), text(size: 6.5pt, fill: accent)[否], anchor: "south", padding: 0.08)
  out(4.2, [强制缺失], accent)
  line((8.4, 0.6), (12.2, 0.6), stroke: w, mark: arrow(accent))
  content((10.3, 0.6), text(size: 6.5pt, fill: accent)[是], anchor: "south", padding: 0.08)
  out(0, [冲突缺失], accent)
  line((4.2, 0), (4.2, -1.2), stroke: w, mark: arrow(accent))
  content((4.4, -0.6), text(size: 6.5pt, fill: accent)[否], anchor: "west")
  rect((0, -2.4), (8.4, -1.2), radius: 0.12, stroke: 1.1pt + accent, fill: accent.lighten(88%))
  content((4.2, -1.8), text(fill: accent, weight: "bold")[容量缺失])
})
