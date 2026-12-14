// 第 0 步：并发与并行的区别，以及本机的处理器拓扑。
// 上面两组是同一个程序的两种执行：两条执行流挤在一个逻辑处理器上时只能交错，
// 分在两个物理核上才真的同时推进。右边是本机的拓扑，它决定了这台机器能走到哪一步。
#import "common.typ": *
#show: base
#let u = 0.0105
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.6
  let bar(y, a, b, col) = rect((x0 + a * u, y), (x0 + b * u, y + 0.4), fill: col,
    stroke: 0.4pt + ink)
  // 两条线程绑在同一个逻辑处理器上：交错执行，总时间 0.495 秒
  content((x0 - 0.15, 3.1), anchor: "east", small[0 号逻辑处理器])
  for i in range(6) {
    bar(2.9, i * 82, i * 82 + 41, grey)
    bar(2.9, i * 82 + 41, (i + 1) * 82, accent.lighten(55%))
  }
  content((x0 + 250 * u, 3.45), anchor: "south", small[两条执行流同时存在，一次却只推进一条])
  // 两条线程各占一个物理核：同时推进，总时间 0.254 秒
  content((x0 - 0.15, 2.05), anchor: "east", small[0 号逻辑处理器])
  content((x0 - 0.15, 1.45), anchor: "east", small[1 号逻辑处理器])
  bar(1.85, 0, 254, grey)
  bar(1.25, 0, 254, accent.lighten(55%))
  content((x0 + 127 * u, 2.05), tiny[线程 0 算完自己那一半])
  content((x0 + 127 * u, 1.45), tiny[线程 1 算完自己那一半])
  // 时间轴
  line((x0, 0.95), (x0 + 540 * u, 0.95), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 100, 200, 300, 400, 500) {
    line((x0 + c * u, 0.95), (x0 + c * u, 0.85), stroke: 0.7pt + ink)
    content((x0 + c * u, 0.78), anchor: "north", tiny[#c])
  }
  content((x0 + 540 * u + 0.1, 0.95), anchor: "west", small[毫秒])
  line((x0 + 254 * u, 1.15), (x0 + 254 * u, 3.4), stroke: (dash: "dashed", paint: accent))
  line((x0 + 495 * u, 2.8), (x0 + 495 * u, 3.4), stroke: (dash: "dashed", paint: ink))
  // 图例
  rect((x0, 0.35), (x0 + 0.3, 0.6), fill: grey, stroke: 0.4pt + ink)
  content((x0 + 0.4, 0.475), anchor: "west", tiny[线程 0])
  rect((x0 + 1.5, 0.35), (x0 + 1.8, 0.6), fill: accent.lighten(55%), stroke: 0.4pt + ink)
  content((x0 + 1.9, 0.475), anchor: "west", tiny[线程 1])
  // 右侧：本机的拓扑
  let bx = x0 + 6.3
  rect((bx, 0.3), (bx + 3.5, 3.5), radius: 0.12, stroke: 0.8pt + ink, fill: white)
  content((bx + 1.75, 3.33), small[本机：1 个插槽，2 个物理核])
  for (name, cx) in (([物理核 0], bx + 0.2), ([物理核 1], bx + 1.85)) {
    rect((cx, 1.35), (cx + 1.45, 3.0), radius: 0.1, stroke: 0.8pt + accent,
      fill: accent.lighten(92%))
    content((cx + 0.725, 2.83), tiny(name))
    content((cx + 0.725, 1.73), tiny[L1d 32 KiB])
    content((cx + 0.725, 1.52), tiny[L2 256 KiB])
  }
  for (lab, cx) in (([0], bx + 0.33), ([2], bx + 0.94), ([1], bx + 1.98), ([3], bx + 2.59)) {
    unit(draw, (cx, 2.1), (cx + 0.52, 2.62), tiny(lab), new: true)
  }
  content((bx + 1.75, 1.05), tiny[L3 共享 55 MiB])
  content((bx + 1.75, 0.78), tiny[同一个物理核上的两个号是一对同胞])
  content((bx + 1.75, 0.55), tiny[方框里的数字是逻辑处理器的编号])
  content((x0 - 1.5, 0.0), anchor: "north-west", box(width: 13cm, small[
    同一个程序，同一份划分，只换一件事：两条线程落在哪里。一个逻辑处理器上得到的是并发，
    两个物理核上得到的才是并行。])
  )
})
