// 第 3 步：加速比随粒度阈值的变化，两条线程。横轴是一个任务平均摊到多少工作，
// 从左往右越切越细。数字由 ../code/t3.c 测得。
#import "common.typ": *
#show: base
#let sp = (1.31, 1.80, 1.90, 1.96, 1.98, 1.95, 1.88, 1.77, 1.68)
#let lab = ([182 ms], [45 ms], [5.7 ms], [710 µs], [89 µs], [6.3 µs], [1.2 µs], [0.49 µs],
            [0.28 µs])
#let tk = ([1], [7], [63], [511], [4095], [5.7 万], [31 万], [75 万], [130 万])
#canvas(length: 1cm, {
  import draw: *
  let x(i) = 1.1 + i * 1.28
  let y(v) = 0.6 + (v - 1.2) * 3.4
  line((0.8, y(1.2)), (x(8) + 0.5, y(1.2)), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0.8, y(1.2)), (0.8, y(2.12)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (1.2, 1.4, 1.6, 1.8, 2.0) {
    line((0.72, y(v)), (0.8, y(v)), stroke: 0.7pt + ink)
    content((0.66, y(v)), anchor: "east", tiny[#v])
  }
  content((0.6, y(2.12)), anchor: "south-east", small[加速比])
  line((0.8, y(1.95)), (x(8) + 0.3, y(1.95)), stroke: (dash: "dotted", paint: luma(150)))
  content((x(8) + 0.3, y(1.96)), anchor: "south-east",
    tiny(text(fill: luma(110))[本机两个物理核的上限 1.95]))
  for i in range(8) {
    line((x(i), y(sp.at(i))), (x(i + 1), y(sp.at(i + 1))), stroke: 1.2pt + accent)
  }
  for i in range(9) {
    circle((x(i), y(sp.at(i))), radius: 0.055, fill: accent, stroke: none)
    content((x(i), y(1.2) - 0.12), anchor: "north", tiny(lab.at(i)))
    content((x(i), y(1.2) - 0.42), anchor: "north", tiny(text(fill: luma(110), tk.at(i))))
  }
  content((x(4), y(1.98) + 0.12), anchor: "south", tiny(text(fill: accent)[1.98]))
  content((x(0), y(1.31) + 0.12), anchor: "south-west", tiny[切得太粗，负载不均])
  content((x(8), y(1.68) - 0.12), anchor: "north-east", tiny[切得太细，框架开销]) 
  content((x(4), y(1.2) - 0.75), anchor: "north", small[一个任务平均摊到的工作（上）与任务个数（下）])
  content((0.5, y(1.2) - 1.1), anchor: "north-west", box(width: 12cm, small[
    两端各有一个原因：左端最慢的那条线程决定全局，右端每一次派生加汇合要付出约 50 纳秒。
    最优的那一档在一个任务 89 微秒上下，比单次派生的开销高三个数量级——
    再往细切并不是开销大到不能忍，而是负载早已均匀，细切换不来任何东西。]))
})
