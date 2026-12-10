// 第 4 步：写回与写分配。每行多一个脏位，写命中只改缓存，脏块被替换时才写回主存。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 3), (3.2, 5), [处理器])
  unit(draw, (20, 3), (23.4, 5), [主存])
  // 缓存
  rect((6.5, 1.6), (16.5, 6.6), radius: 0.15, stroke: 1pt + ink, fill: grey)
  content((11.5, 6.15), text(weight: "bold")[缓存])
  let cell(x0, x1, y, body, new: false) = {
    rect((x0, y), (x1, y + 0.9), stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(80%) } else { white })
    content(((x0 + x1) / 2, y + 0.45), small(body))
  }
  let lines = ((4.4, [1], [1], [标记 2]), (3.2, [1], [0], [标记 7]), (2.0, [0], [0], [标记 0]))
  content((7.4, 5.7), small[V], anchor: "south")
  content((8.4, 5.7), text(size: 6.5pt, fill: accent)[D], anchor: "south")
  for (y, v, d, t) in lines {
    cell(7.0, 7.8, y, v)
    cell(7.8, 8.9, y, d, new: true)
    cell(8.9, 11.0, y, t)
    cell(11.0, 16.0, y, [64 字节的数据块])
  }
  // 三种操作
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  line((3.2, 4.5), (6.5, 4.5), stroke: w, mark: arrow(accent)); tag((4.85, 4.5), [1])
  line((20, 4.0), (16.5, 4.0), stroke: w, mark: arrow(accent)); tag((18.25, 4.0), [2])
  line((16.5, 3.0), (20, 3.0), stroke: w, mark: arrow(accent)); tag((18.25, 3.0), [3])
})
