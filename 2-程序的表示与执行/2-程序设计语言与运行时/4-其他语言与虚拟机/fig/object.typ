// 第 2 步：堆上的对象与方法表。蓝色是这一步新加的头部字和两张表。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.4
  // 堆上的两个对象
  content((0, 2.3), anchor: "west", small[堆])
  unit(draw, (0, 1.5), (1.5, 1.5 + h), small(mono("方法表地址")), new: true)
  unit(draw, (0, 1.5 - h), (1.5, 1.5), small(mono("字段 0")))
  content((0.75, 1.5 - h - 0.08), anchor: "north", small[#mono("this") 段的基址在这里])
  content((-0.1, 1.5 + h / 2), anchor: "east", small(text(fill: accent)[头部]))

  unit(draw, (0, 0.3), (1.5, 0.3 + h), small(mono("方法表地址")), new: true)
  unit(draw, (0, 0.3 - h), (1.5, 0.3), small(mono("字段 0")))

  // 两张方法表
  let tx = 4.4
  content((tx, 2.3), anchor: "west", small[方法表])
  unit(draw, (tx, 1.5), (tx + 1.9, 1.5 + h), small(mono("槽 0: Counter.bump")), new: true)
  unit(draw, (tx, 1.5 - h), (tx + 1.9, 1.5), small(mono("槽 1: get")), new: true)
  unit(draw, (tx, 0.3), (tx + 1.9, 0.3 + h), small(mono("槽 0: Doubler.bump")), new: true)
  unit(draw, (tx, 0.3 - h), (tx + 1.9, 0.3), small(mono("槽 1: get")), new: true)

  line((1.55, 1.5 + h / 2), (tx - 0.3, 1.5 + h / 2), stroke: 0.8pt + accent, mark: arrow(accent))
  line((1.55, 0.3 + h / 2), (tx - 0.3, 0.3 + h / 2), stroke: 0.8pt + accent, mark: arrow(accent))
})
