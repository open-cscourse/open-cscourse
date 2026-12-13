// Go 的逃逸分析：证明得了活不过本次调用就留在栈帧上，证明不了就挪到堆上。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.42
  let w = 2.2
  // 左边一列：两个函数
  unit(draw, (0, 1.9), (w, 1.9 + h), small(mono("stays(n)")))
  unit(draw, (0, 0.6), (w, 0.6 + h), small(mono("escapes(n)")))

  // 右边：栈帧与堆
  unit(draw, (3.4, 1.9), (5.9, 1.9 + h), small[本次调用的栈帧])
  unit(draw, (3.4, 0.6), (5.9, 0.6 + h), small[垃圾回收管的堆], new: true)
  line((w + 0.1, 1.9 + h / 2), (3.35, 1.9 + h / 2), stroke: 0.8pt + ink, mark: arrow(ink))
  line((w + 0.1, 0.6 + h / 2), (3.35, 0.6 + h / 2), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.75, 1.9 + h + 0.1), anchor: "south", small[#mono("does not escape")])
  content((2.75, 0.6 + h + 0.1), anchor: "south",
    small(text(fill: accent)[#mono("moved to heap: v")]))

  content((6.1, 1.9 + h / 2), anchor: "west", small[一百万次调用，堆上多出 0 个对象])
  content((6.1, 0.6 + h / 2), anchor: "west",
    small(text(fill: accent)[一百万次调用，堆上多出 1000000 个对象]))
})
