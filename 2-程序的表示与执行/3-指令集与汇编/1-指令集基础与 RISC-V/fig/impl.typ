// 同一个状态机的两种实现。内部形式与译码缓存是实现自己的东西，程序看不见。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let box(x, w, title, new) = {
    rect((x, 2.0), (x + w, 5.3), radius: 0.1, stroke: (if new { 1pt + accent } else { 0.8pt + ink }),
      fill: if new { accent.lighten(94%) } else { white })
    content((x + w / 2, 5.05), align(center, text(fill: if new { accent } else { ink }, small(title))))
  }
  box(0, 5.6, [实现甲，每取到一条指令就重新译码一次], false)
  box(6.4, 7.0, [实现乙，每条指令只译码一次，译出的内部形式留着反复用], true)

  // 实现甲
  unit(draw, (0.3, 4.1), (2.0, 4.7), [取指])
  unit(draw, (2.2, 4.1), (3.9, 4.7), [译码])
  unit(draw, (4.1, 4.1), (5.3, 4.7), [执行])
  for x in (2.0, 3.9) { line((x, 4.4), (x + 0.2, 4.4), stroke: 0.9pt + ink, mark: arrow(ink)) }
  content((2.8, 3.55), anchor: "north", align(center, small[
    每执行一条指令都要重新拆一遍字段、\ 重新把四种格式的立即数都拼一遍]))
  content((2.8, 2.32), align(center, small[实测每条指令约 7.9 纳秒]))

  // 实现乙
  unit(draw, (6.7, 4.1), (8.2, 4.7), [取指])
  unit(draw, (8.4, 4.4 - 0.3), (10.1, 4.7), [查缓存], new: true)
  unit(draw, (10.3, 4.1), (11.5, 4.7), [执行])
  for x in (8.2, 10.1) { line((x, 4.4), (x + 0.2, 4.4), stroke: 0.9pt + accent, mark: arrow(accent)) }
  unit(draw, (6.9, 3.0), (11.9, 3.7), [内部形式是操作码、三个寄存器编号、\ 拼好的立即数],
    new: true, bg: white)
  line((9.25, 4.1), (9.25, 3.7), stroke: 0.9pt + accent, mark: both(accent))
  content((9.9, 2.72), align(center, small[缓存里有就不必再译码，三千万条指令只译码了三次]))
  content((9.9, 2.32), align(center, text(fill: accent, small[实测每条指令约 5.8 纳秒，快约 1.4 倍])))

  // 共同的状态轨迹
  rect((0, 0.5), (13.4, 1.6), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(88%))
  content((6.7, 1.28), align(center, text(fill: accent, small[
    同一份二进制，同一条状态轨迹])))
  content((6.7, 0.82), align(center, small[
    每条指令之后的 PC 与 32 个寄存器逐位相同，累积校验和都是 #mono[trace=709090bfad336bc1]]))
  for x in (2.8, 9.9) { line((x, 2.0), (x, 1.6), stroke: 0.9pt + ink, mark: arrow(ink)) }
})
