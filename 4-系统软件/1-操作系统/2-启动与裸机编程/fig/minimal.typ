// 第 6 步：最小系统。左边是多核机器上入口代码要做的分流，右边是内核问清硬件之后
// 报出的内存布局，数字取自 -smp 4 的一次实测。蓝色是这一步新加的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.6), anchor: "south-west", small[四个 hart 都从 `_start` 开始])
  for i in range(4) {
    unit(draw, (0.0 + i * 1.15, 4.8), (1.0 + i * 1.15, 5.5), small[hart #i], new: i != 0)
    line((0.5 + i * 1.15, 4.8), (0.5 + i * 1.15, 4.4), stroke: 0.8pt + ink)
  }
  line((0.5, 4.4), (3.95, 4.4), stroke: 0.8pt + ink)
  unit(draw, (0.8, 3.6), (3.6, 4.3), small[`bnez a0, park`], new: true)
  line((2.2, 3.6), (2.2, 3.2), stroke: 1pt + ink, mark: arrow(ink))
  unit(draw, (0.0, 2.3), (2.0, 3.1), small[a0 = 0\ 装 gp、sp\ 搬数据、清 .bss])
  unit(draw, (2.4, 2.3), (4.4, 3.1), small[a0 ≠ 0\ `wfi` 原地等着], new: true)
  line((1.9, 3.2), (1.0, 3.2), (1.0, 3.1), stroke: 1pt + ink, mark: arrow(ink))
  line((2.5, 3.2), (3.4, 3.2), (3.4, 3.1), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (0.0, 1.4), (2.0, 2.1), small[`kmain`])
  line((1.0, 2.3), (1.0, 2.1), stroke: 1pt + ink, mark: arrow(ink))

  content((5.6, 5.6), anchor: "south-west", small[内核从设备树问出来并报出的布局])
  unit(draw, (5.6, 4.4), (11.0, 5.5), small[主存 0x80000000 .. 0x88000000\ 共 128 MiB，由 `/memory` 的 `reg` 给出], new: true)
  unit(draw, (5.6, 3.5), (11.0, 4.3), small[内核映像 0x80000000 .. 0x80104090])
  unit(draw, (5.6, 2.6), (11.0, 3.4), small[其中 `.bss` 0x80100010 起，栈顶 0x80104090])
  unit(draw, (5.6, 1.7), (11.0, 2.5), small[可用堆区 0x80104090 .. 0x88000000，共 126 MiB], new: true)
  unit(draw, (5.6, 0.8), (11.0, 1.6), small[串口 0x10000000，输入时钟 3686400 Hz，分频 2], new: true)
})
