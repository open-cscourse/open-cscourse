// 第 2 步：一致性的含义。对同一个块，时间被分成只读时期和读写时期，读写时期里只有一个核能访问它。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let X(t) = t * 1.4
  // 每个时期：起止、哪些核可以访问、是否有一个核在写
  let epochs = (
    (0, 3, (0, 1, 2), false), (3, 5, (1,), true), (5, 8, (0, 2), false),
    (8, 10, (0,), true), (10, 12, (1, 2), false))
  let rowy(c) = -c * 1.5
  for c in range(3) {
    content((-0.4, rowy(c) + 0.5), [核 #c], anchor: "east")
    line((0, rowy(c)), (X(12), rowy(c)), stroke: 0.4pt + luma(200))
  }
  for (a, b, cores, rw) in epochs {
    for c in cores {
      rect((X(a) + 0.05, rowy(c) + 0.1), (X(b) - 0.05, rowy(c) + 0.9), radius: 0.08,
        stroke: 0.8pt + if rw { accent } else { ink }, fill: if rw { accent.lighten(70%) } else { grey })
      content(((X(a) + X(b)) / 2, rowy(c) + 0.5), small(if rw { [读和写] } else { [只读] }))
    }
    line((X(b), 1.4), (X(b), -3.4), stroke: (paint: luma(170), dash: "dashed", thickness: 0.6pt))
    content(((X(a) + X(b)) / 2, 1.8), text(size: 6.5pt, fill: if rw { accent } else { ink },
      weight: if rw { "bold" } else { "regular" }, if rw { [读写时期] } else { [只读时期] }))
  }
  line((0, -3.9), (X(12) + 0.4, -3.9), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(6), -4.3), small[时间，对同一个缓存块而言], anchor: "north")
})
