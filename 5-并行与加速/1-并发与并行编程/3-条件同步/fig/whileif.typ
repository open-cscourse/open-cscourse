// 第 3 步：一次 broadcast 把三个消费者一起叫醒，队列里却只有一个元素。
// 红色是用 if 的后果，蓝色是用 while 的正确做法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0.0, 1.6), (1.6, 2.3), [生产者])
  content((0.8, 1.45), anchor: "north", tiny[放入 1 个元素\ 然后 `broadcast`])
  for i in range(3) {
    let y = 2.55 - i * 0.95
    line((1.75, 1.95), (2.9, y + 0.3), stroke: (paint: accent, thickness: 0.8pt),
      mark: arrow(accent))
    unit(draw, (2.9, y), (4.3, y + 0.6), tiny[消费者 #(i + 1) 醒来], new: true)
  }
  content((2.1, 2.6), anchor: "south", tiny(text(fill: accent)[三个一起醒]))
  // 第一个人拿走了唯一的元素
  unit(draw, (5.0, 2.55), (6.9, 3.15), tiny[队列里有 1 个，取走], bg: good.lighten(85%),
    stroke-paint: good)
  line((4.35, 2.85), (4.95, 2.85), stroke: 0.8pt + good, mark: arrow(good))
  // 后两个人面对的是空队列
  for i in (1, 2) {
    let y = 2.55 - i * 0.95
    line((4.35, y + 0.3), (4.95, y + 0.3), stroke: 0.8pt + ink, mark: arrow(ink))
    unit(draw, (5.0, y), (6.9, y + 0.6), tiny[队列已经空了], bg: grey)
  }
  unit(draw, (7.85, 1.95), (10.25, 2.55), tiny[用 `if`：直接去取，扑空 3188 次],
    stroke-paint: warn, bg: warn.lighten(90%))
  unit(draw, (7.85, 1.1), (10.25, 1.7), tiny[用 `while`：重查条件，接着睡], new: true)
  line((6.95, 1.95), (7.8, 2.25), stroke: 0.8pt + warn, mark: arrow(warn))
  line((6.95, 1.6), (7.8, 1.4), stroke: 0.8pt + accent, mark: arrow(accent))
  content((0.0, 0.5), anchor: "north-west", small[
    被唤醒只说明状态可能变了，不说明轮到自己。POSIX 还允许无人通知时的虚假唤醒，
    因此等待一律要写在循环里。])
})
