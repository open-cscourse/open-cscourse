// 第 1 步：一个共享队列，线程做完一个任务回来领下一个。蓝色是这一步新加的队列与计数器。
// 右边是加速比随任务数的变化，数字由 ../code/t1.c 测得。
#import "common.typ": *
#show: base
#let ms = (2, 4, 8, 32, 128, 512)
#let s2 = (1.31, 1.78, 1.80, 1.98, 1.97, 1.95)
#let s4 = (1.30, 1.63, 1.54, 2.19, 2.20, 2.19)
#canvas(length: 1cm, {
  import draw: *
  // 左：机制
  rect((0, 2.35), (5.0, 3.25), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
  for j in range(10) {
    rect((0.18 + j * 0.46, 2.55), (0.18 + j * 0.46 + 0.34, 3.05), radius: 0.06,
      stroke: 0.5pt + ink, fill: white)
  }
  content((5.15, 2.8), anchor: "west", tiny[⋯])
  content((2.5, 3.38), anchor: "south", small(text(fill: accent)[共享队列，512 个单元切成 M 个任务]))
  unit(draw, (5.6, 2.45), (7.2, 3.15), tiny[共享计数器 next_task], new: true)
  for i in range(4) {
    let cx = 0.55 + i * 1.5
    unit(draw, (cx, 0.9), (cx + 1.1, 1.5), tiny[线程 #i])
    line((cx + 0.55, 1.5), (cx + 0.55, 2.35), stroke: 0.7pt + accent, mark: (
      start: ">", end: ">", fill: accent, scale: 0.5))
  }
  content((0.1, 0.65), anchor: "north-west", tiny[做完一个回来领下一个，领号这件事由一条原子加完成])
  // 右：加速比随任务数
  let bx = 8.3
  let x(i) = bx + 0.62 * i
  let y(v) = 0.9 + 1.0 * (v - 1.0)
  line((bx - 0.1, y(1.0)), (x(5) + 0.3, y(1.0)), stroke: 0.8pt + ink, mark: arrow(ink))
  line((bx - 0.1, y(1.0)), (bx - 0.1, y(2.45)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (1.0, 1.5, 2.0) {
    line((bx - 0.18, y(v)), (bx - 0.1, y(v)), stroke: 0.7pt + ink)
    content((bx - 0.24, y(v)), anchor: "east", tiny[#v])
  }
  content((bx - 0.3, y(2.45)), anchor: "south-east", small[加速比])
  for i in range(6) { content((x(i), y(1.0) - 0.12), anchor: "north", tiny[#ms.at(i)]) }
  content((x(2.5), y(1.0) - 0.42), anchor: "north", small[任务数 M])
  for i in range(5) {
    line((x(i), y(s4.at(i))), (x(i + 1), y(s4.at(i + 1))),
      stroke: (dash: "dashed", paint: ink, thickness: 0.9pt))
    line((x(i), y(s2.at(i))), (x(i + 1), y(s2.at(i + 1))), stroke: 1.2pt + accent)
  }
  for i in range(6) {
    circle((x(i), y(s4.at(i))), radius: 0.045, fill: ink, stroke: none)
    circle((x(i), y(s2.at(i))), radius: 0.055, fill: accent, stroke: none)
  }
  content((x(3), y(1.98) + 0.1), anchor: "south", tiny(text(fill: accent)[1.98]))
  content((x(4), y(2.20) + 0.1), anchor: "south-west", tiny[四条线程 2.20])
  content((x(0), y(1.31) - 0.1), anchor: "north-west", tiny(text(fill: accent)[两条线程 1.31]))
  content((0, -0.1), anchor: "north-west", box(width: 13.5cm, small[
    任务数一旦远多于线程数，先做完的线程就会把剩下的活接过去，忙闲不均系数从 1.52 降到 1.00，
    两条线程的加速比从 1.31 升到 1.98，已经顶到本机两个物理核给得出的上限。]))
})
