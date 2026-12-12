// 异常与中断在“什么时候发生”上的区别。两行的地址和编号取自 code/ 下第 2 步与第 4 步的实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pale = (fill: luma(248), stroke: (dash: "dashed", paint: ink, thickness: 0.8pt))
  let row(y, a, b, c) = {
    unit(draw, (0, y), (2.3, y + 0.7), align(center, small(a)))
    unit(draw, (2.45, y), (4.75, y + 0.7), align(center, small(b)), bg: white)
    rect((5.15, y), (7.45, y + 0.7), radius: 0.1, ..pale)
    content((6.3, y + 0.35), align(center, small(c)))
    unit(draw, (8.4, y), (11.8, y + 0.7), align(center, small[陷入处理程序，入口在 mtvec]))
  }
  // 上面一行是异常
  content((-0.15, 3.95), anchor: "east", align(right, small[异常]))
  row(3.6, [0x1c\ addi x3, x0, 0x300], text(fill: warn)[0x20\ 非法指令], [0x24\ addi x10, x0, 1])
  content((3.6, 4.42), anchor: "south", text(fill: warn, small[
    异常由这条指令自己引起，它没有生效，mepc 记下它的地址 0x20]))
  line((3.6, 3.6), (3.6, 3.2), (10.1, 3.2), (10.1, 3.6), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.6, 3.3), anchor: "south", text(fill: accent, small[这条指令一执行到就立刻转过去]))

  // 下面一行是中断
  content((-0.15, 1.65), anchor: "east", align(right, small[中断]))
  row(1.3, [第 38 条\ 0x28 addi x2], [第 39 条\ 0x2c beq], [第 40 条\ 0x24 addi x1])
  line((4.95, 1.05), (4.95, 2.3), stroke: 0.9pt + accent)
  content((4.95, 2.35), anchor: "south", text(fill: accent, small[
    中断在这两条指令之间被接受，mepc 记下还没有开始的那条指令的地址 0x24]))
  line((3.6, 0.75), (3.6, 1.3), stroke: 0.9pt + warn, mark: arrow(warn))
  content((3.6, 0.7), anchor: "north", text(fill: warn, small[计时器到点]))
  line((4.95, 1.05), (4.95, 0.9), (10.1, 0.9), (10.1, 1.3), stroke: 0.9pt + accent,
    mark: arrow(accent))
  content((7.6, 1.0), anchor: "south", text(fill: accent, small[等当前这条指令做完再转过去]))
})
