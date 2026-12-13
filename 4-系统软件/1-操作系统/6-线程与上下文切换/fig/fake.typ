// 第 1 步：给一条还没跑过的执行流伪造第一现场。蓝色的三格是伪造时写进去的有用内容，
// 灰色的四格填零，第一次切过来时它们会被原样弹进寄存器。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let row(i, reg, val, new: false) = {
    unit(draw, (0, i * 0.52), (1.5, i * 0.52 + 0.46), small(reg), bg: white)
    unit(draw, (1.5, i * 0.52), (5.4, i * 0.52 + 0.46), small(val), new: new, bg: white)
  }
  row(0, [`%r15`], [0])
  row(1, [`%r14`], [0])
  row(2, [`%r13`], [入口函数 `entry` 的地址], new: true)
  row(3, [`%r12`], [要传给它的参数 `arg`], new: true)
  row(4, [`%rbx`], [0])
  row(5, [`%rbp`], [0])
  row(6, [返回地址], [跳板 `sw_start` 的地址], new: true)
  content((2.7, 3.76), anchor: "south", small[新执行流栈顶那 56 个字节])
  line((-0.4, 0.23), (-0.05, 0.23), stroke: 0.9pt + accent, mark: arrow(accent))
  content((-0.45, 0.23), anchor: "east", small(text(fill: accent, [记在\ 结构体里\ 的 `sp`])))
  // 跳板
  unit(draw, (6.1, 1.6), (9.9, 3.0), none, new: true)
  content((8.0, 3.12), anchor: "south", small[`sw_start` 两条指令])
  content((8.0, 2.65), small[`movq %r12, %rdi`])
  content((8.0, 2.25), small[`jmp *%r13`])
  content((8.0, 1.82), small(text(fill: accent, [用跳转而不是调用])))
  line((5.45, 3.35), (6.05, 2.9), stroke: 0.9pt + accent, mark: arrow(accent))
})
