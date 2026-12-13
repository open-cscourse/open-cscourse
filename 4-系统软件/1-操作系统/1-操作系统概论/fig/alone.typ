// 第 0 步：一台只跑一个程序的机器。蓝色是程序自己拥有的全部东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 程序的状态
  rect((0, 2.6), (6.4, 5.5), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((3.2, 5.28), small(text(fill: accent)[程序的状态由栈帧的列表和全局变量构成]))
  let fr = (
    [`hanoi(3, 1→3, 2)` pc=2],
    [`hanoi(2, 2→3, 1)` pc=0],
    [`hanoi(1, 2→1, 3)` pc=0],
  )
  for (k, f) in fr.enumerate() {
    let y = 4.5 - k * 0.52
    rect((0.25, y), (4.3, y + 0.44), radius: 0.05, stroke: 0.7pt + accent, fill: white)
    content((0.4, y + 0.22), anchor: "west", small(f))
  }
  content((4.45, 4.72), anchor: "west", small(text(fill: accent)[栈顶，下一条语句在这里]))
  rect((0.25, 2.85), (4.3, 3.29), radius: 0.05, stroke: 0.7pt + accent, fill: white)
  content((0.4, 3.07), anchor: "west", small[全局变量 `moves = 2`])
  content((4.45, 3.07), anchor: "west", small(text(fill: accent)[一直都在]))

  // 硬件
  unit(draw, (0, 0.7), (6.4, 1.9), align(center, small[处理器取指令、执行、更新状态，永不停下]))
  line((3.2, 2.6), (3.2, 1.9), stroke: 0.9pt + accent, mark: both(accent))
  content((3.3, 2.25), anchor: "west", small[每执行一条语句就迁移一次状态])

  // 它做不到的三件事
  content((7.3, 5.28), anchor: "west", small(text(fill: warn)[它独自做不到的三件事]))
  let bad = (
    [同时跑两个程序，一个 `jmp .` 就把机器占住了],
    [挡住别的程序改坏自己的数据，内存是公用的],
    [安全地共享设备，谁都能直接写设备寄存器],
  )
  for (k, b) in bad.enumerate() {
    let y = 4.3 - k * 0.72
    rect((7.3, y), (13.4, y + 0.6), radius: 0.05, stroke: 0.7pt + warn, fill: warn.lighten(94%))
    content((7.45, y + 0.3), anchor: "west", small(text(fill: warn, b)))
  }
  content((7.3, 1.9), anchor: "west",
    box(width: 6.0cm, par(leading: 0.5em, small[还有一件，它连停下来都要别人帮忙，`exit` 是一次系统调用。实测这样一个不链接标准库的程序正文段只有 165 字节，运行中一共发出三次系统调用。])))
})
