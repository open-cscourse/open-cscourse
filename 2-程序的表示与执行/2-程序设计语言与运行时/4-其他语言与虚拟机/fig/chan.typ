// Go：四个工作协程挂在一个任务通道上，结果送回另一个通道。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.42
  unit(draw, (0, 1.5), (1.5, 1.5 + h), small[派发协程])
  unit(draw, (2.2, 1.5), (3.9, 1.5 + h), small(mono("jobs 通道")), new: true)
  line((1.5, 1.5 + h / 2), (2.2, 1.5 + h / 2), stroke: 0.8pt + ink, mark: arrow(ink))
  for k in range(4) {
    let y = 2.6 - k * (h + 0.14)
    unit(draw, (4.6, y), (6.1, y + h), small[工作协程 #(k + 1)])
    line((3.95, 1.5 + h / 2), (4.55, y + h / 2), stroke: 0.6pt + accent, mark: arrow(accent))
    line((6.15, y + h / 2), (6.75, 1.5 + h / 2), stroke: 0.6pt + accent, mark: arrow(accent))
  }
  unit(draw, (6.8, 1.5), (8.4, 1.5 + h), small(mono("out 通道")), new: true)
  unit(draw, (8.9, 1.5), (10.2, 1.5 + h), small[主协程求和])
  line((8.45, 1.5 + h / 2), (8.85, 1.5 + h / 2), stroke: 0.8pt + ink, mark: arrow(ink))
})
