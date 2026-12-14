// 第 1 步与第 2 步之间：取一次任务要花多少纳秒。灰色是所有线程抢同一个计数器，
// 蓝色是各取各的队列。数字由 ../code/t1.c 与 ../code/t2.c 的空转循环测得。
#import "common.typ": *
#show: base
#let shared = (10.3, 38.6, 86.6)
#let own = (19.3, 20.2, 43.0)
#canvas(length: 1cm, {
  import draw: *
  let y(v) = 0.6 + v * 0.028
  let gx(i) = 1.3 + i * 2.5
  line((0.9, y(0)), (gx(2) + 1.5, y(0)), stroke: 0.8pt + ink)
  line((0.9, y(0)), (0.9, y(100)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 20, 40, 60, 80) {
    line((0.82, y(v)), (0.9, y(v)), stroke: 0.7pt + ink)
    content((0.76, y(v)), anchor: "east", tiny[#v])
  }
  content((0.7, y(100)), anchor: "south-east", small[纳秒])
  for i in range(3) {
    let n = (1, 2, 4).at(i)
    rect((gx(i), y(0)), (gx(i) + 0.8, y(shared.at(i))), stroke: 0.5pt + ink, fill: grey)
    content((gx(i) + 0.4, y(shared.at(i)) + 0.06), anchor: "south", tiny[#shared.at(i)])
    rect((gx(i) + 0.95, y(0)), (gx(i) + 1.75, y(own.at(i))), stroke: 0.5pt + accent,
      fill: accent.lighten(60%))
    content((gx(i) + 1.35, y(own.at(i)) + 0.06), anchor: "south", tiny[#own.at(i)])
    content((gx(i) + 0.875, y(0) - 0.12), anchor: "north", tiny[#n 条线程])
  }
  rect((gx(0), -0.85), (gx(0) + 0.3, -0.6), stroke: 0.5pt + ink, fill: grey)
  content((gx(0) + 0.4, -0.725), anchor: "west", tiny[抢同一个计数器])
  rect((gx(1) + 0.5, -0.85), (gx(1) + 0.8, -0.6), stroke: 0.5pt + accent,
    fill: accent.lighten(60%))
  content((gx(1) + 0.9, -0.725), anchor: "west", tiny[各取各的双端队列])
  content((0.7, -1.05), anchor: "north-west", box(width: 10cm, small[
    共享计数器那一列从 10.3 纳秒涨到 38.6 再涨到 86.6，因为计数器那条缓存行要在几个核之间来回搬；
    私有队列那一列从 10.3 变成 19.3（一次加解锁是两次原子操作），但一条线程与两条线程几乎一样，
    四条线程的 43.0 里有一半是四条线程挤在两个物理核上造成的。]))
})
