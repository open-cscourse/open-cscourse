// 第 6 步：把同一个队列当作任务队列，就得到一个最小线程池。
// 右边是实测吞吐：任务里有正事时扩到逻辑处理器个数为止，任务是空的时反而越加越慢。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0.0, 1.9), (1.5, 2.6), [提交者])
  for i in range(6) {
    let x = 2.1 + i * 0.42
    unit(draw, (x, 1.95), (x + 0.38, 2.55), [],
      bg: if i < 4 { accent.lighten(80%) } else { white })
  }
  content((3.35, 2.65), anchor: "south", tiny[深 256 的任务队列])
  line((1.55, 2.25), (2.05, 2.25), stroke: 0.9pt + ink, mark: arrow(ink))
  for i in range(4) {
    let y = 3.3 - i * 0.72
    line((4.7, 2.25), (5.3, y + 0.25), stroke: 0.8pt + accent, mark: arrow(accent))
    unit(draw, (5.35, y), (7.0, y + 0.5), tiny[工作线程 #(i + 1)], new: true)
  }
  content((5.35, 4.0), anchor: "west", tiny(text(fill: accent)[队列空就挂起，有任务就被叫醒]))
  // 右边的吞吐
  let xs = 7.6
  content((xs, 3.75), anchor: "west", tiny[每个任务 50 微秒时的吞吐（万次每秒）])
  let v = ((1, 1.78), (2, 3.48), (4, 5.62), (8, 6.43))
  for (i, p) in v.enumerate() {
    let y = 3.3 - i * 0.45
    content((xs + 0.5, y), anchor: "east", tiny[#p.at(0) 个])
    bar(draw, xs + 0.6, y - 0.14, p.at(1) * 0.26, 0.28, accent, [#p.at(1)])
  }
  content((xs, 1.3), anchor: "west", tiny[空任务时的吞吐（百万次每秒）])
  let v2 = ((1, 3.42), (2, 2.00), (4, 1.63), (8, 0.66))
  for (i, p) in v2.enumerate() {
    let y = 0.85 - i * 0.45
    content((xs + 0.5, y), anchor: "east", tiny[#p.at(0) 个])
    bar(draw, xs + 0.6, y - 0.14, p.at(1) * 0.42, 0.28, warn, [#p.at(1)])
  }
  content((0.0, -1.35), anchor: "north-west", small[
    任务里有 50 微秒正事时，吞吐涨到四个线程之后只再多一成，那正是本机逻辑处理器的个数。\
    任务是空壳时，瓶颈已经是那一把队列锁，八个线程只剩一个线程时的五分之一。])
})
