// 下一行预取：缺失时取这个块后面的几个块；第一次用到预取来的块时，再往前取一个，让预取保持在需求访问之前。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let cell(x, y, body, state) = {
    rect((x, y), (x + 1.7, y + 1.0), stroke: 0.9pt + if state == "pf" { accent } else { ink },
      fill: if state == "pf" { accent.lighten(70%) } else if state == "miss" { luma(200) } else { grey })
    content((x + 0.85, y + 0.5), small(body))
  }
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  // 第一行：块 b 缺失，预取 b+1 到 b+4
  content((-0.3, 5.5), small[块 b 缺失], anchor: "east")
  for i in range(9) {
    let state = if i == 0 { "miss" } else if i <= 4 { "pf" } else { "none" }
    cell(i * 1.9, 4.9, [b#if i > 0 [+#i]], state)
  }
  line((0.85, 4.9), (0.85, 3.9), (5.5, 3.9), (5.5, 4.8), stroke: w, mark: arrow(accent))
  tag((3.2, 3.9), [1])
  content((3.2, 3.35), text(size: 6.5pt, fill: accent)[缺失触发：预取后面的 4 个块], anchor: "north")
  // 第二行：用到 b+1，触发预取 b+5
  content((-0.3, 1.6), small[用到 b+1], anchor: "east")
  for i in range(9) {
    let state = if i == 1 { "miss" } else if i == 5 { "pf" } else if i >= 2 and i <= 4 { "pf" } else { "none" }
    cell(i * 1.9, 1.0, [b#if i > 0 [+#i]], if i == 1 { "hit" } else { state })
  }
  line((2.75, 1.0), (2.75, 0.0), (10.35, 0.0), (10.35, 0.9), stroke: w, mark: arrow(accent))
  tag((6.5, 0.0), [2])
  content((6.5, -0.55), text(size: 6.5pt, fill: accent)[第一次用到预取来的块也触发：再预取 b+5], anchor: "north")
})
