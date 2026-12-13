// 第 6 步：三个周期任务 (5,2)、(7,2)、(11,3) 的前 13 毫秒。上半是单调速率，周期最短的
// 优先级最高，于是 T3 的第一个作业拖到 13 毫秒才做完，错过 11 毫秒的截止时间（红色）；
// 下半是最早截止时间优先，同一组任务一次也不错过。排期由 ../code/sim.c 算出。
#import "common.typ": *
#show: base
#let u = 0.55
#let cols = (accent.lighten(60%), accent.lighten(80%), grey)
#canvas(length: 1cm, {
  import draw: *
  let row(y, label, segs, miss) = {
    content((-0.15, y + 0.26), anchor: "east", small(label))
    for (i, a, b) in segs {
      rect((a * u, y), (b * u, y + 0.52), radius: 0.05, stroke: 0.7pt + ink, fill: cols.at(i))
      content(((a + b) / 2 * u, y + 0.26), text(size: 6pt, [T#(i + 1)]))
    }
    if miss {
      line((11 * u, y - 0.12), (11 * u, y + 0.66), stroke: (paint: warn, thickness: 1pt))
      content((11 * u, y + 0.72), anchor: "south", small(text(fill: warn, [T3 的截止时间])))
      content((13 * u + 0.1, y + 0.26), anchor: "west", small(text(fill: warn, [迟了 2 毫秒])))
    }
  }
  row(1.3, [单调速率],
    ((0, 0, 2), (1, 2, 4), (2, 4, 5), (0, 5, 7), (1, 7, 9), (2, 9, 10), (0, 10, 12), (2, 12, 13)), true)
  row(0.3, [最早截止时间优先],
    ((0, 0, 2), (1, 2, 4), (2, 4, 5), (0, 5, 7), (2, 7, 9), (1, 9, 10), (1, 10, 11), (0, 11, 13)), false)
  line((0, 0.1), (13 * u, 0.1), stroke: 0.7pt + ink)
  for t in range(0, 14) {
    line((t * u, 0.06), (t * u, 0.14), stroke: 0.5pt + ink)
    if calc.rem(t, 2) == 0 { content((t * u, -0.0), anchor: "north", small(str(t))) }
  }
  content((6.5 * u, -0.35), anchor: "north", small[时刻（毫秒）])
})
