// 异常推迟一条指令才被接受时，处理程序返回之后那条指令会被执行第二次。
// 两行的结果由 code/s5.c 分别以默认方式和 late 方式测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col(i) = 2.25 + i * 1.78
  let box(i, y, body, bad: false) = {
    rect((col(i), y), (col(i) + 1.6, y + 0.95), radius: 0.1,
      stroke: 0.9pt + if bad { warn } else { ink },
      fill: if bad { warn.lighten(92%) } else { grey })
    content((col(i) + 0.8, y + 0.475), align(center, small(body)))
  }
  let link(i, j, y) = line((col(i) + 1.6, y + 0.475), (col(j) - 0.03, y + 0.475),
    stroke: 0.9pt + ink, mark: arrow(ink))

  // 精确的机器
  content((2.1, 2.38), anchor: "east", align(right, small[精确的异常\ 最后 x11 是 1]))
  box(0, 1.9, [0x08\ 未实现的指令], bad: true)
  box(2, 1.9, [陷入\ mepc 记 0x08])
  box(3, 1.9, [软件模拟它\ mepc 加 4])
  box(4, 1.9, [mret\ 回到 0x0c])
  box(5, 1.9, [0x0c 的加一\ 执行一次])
  link(0, 2, 1.9)
  link(2, 3, 1.9)
  link(3, 4, 1.9)
  link(4, 5, 1.9)
  content((4.83, 2.92), anchor: "south", text(fill: accent, small[后面那条指令没有机会生效]))

  // 推迟一条指令才接受异常的机器
  content((2.1, 0.78), anchor: "east",
    align(right, text(fill: warn, small[推迟一条指令\ 最后 x11 是 2])))
  box(0, 0.3, [0x08\ 未实现的指令], bad: true)
  box(1, 0.3, [0x0c 的加一\ 抢先生效], bad: true)
  box(2, 0.3, [这时才陷入\ mepc 记 0x08])
  box(3, 0.3, [软件模拟它\ mepc 加 4])
  box(4, 0.3, [mret\ 回到 0x0c])
  box(5, 0.3, [0x0c 的加一\ 又做了一次], bad: true)
  for i in range(5) { link(i, i + 1, 0.3) }
})
