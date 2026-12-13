// 第 2 步：把程序对机器的需求抽象成三个接口。上面两层与平台无关，
// 下面每个平台各实现一次，n 个程序跑在 m 个平台上就从 n×m 份代码降到 n+m 份。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0, 4.6), (10.4, 5.4), small[内核代码与测试程序：只调用下面这几个名字])
  unit(draw, (0, 3.4), (5.1, 4.2), small[`print`：逐字符调用 `putch`], new: true)
  unit(draw, (5.3, 3.4), (10.4, 4.2), small[`malloc`：只在 `heap` 划出的区间里切], new: true)
  content((10.6, 3.8), anchor: "west", small[架构无关\ 的一层])
  line((2.5, 4.6), (2.5, 4.2), stroke: 1pt + ink, mark: arrow(ink))
  line((7.9, 4.6), (7.9, 4.2), stroke: 1pt + ink, mark: arrow(ink))

  unit(draw, (0, 2.2), (3.3, 3.0), small[`heap`\ 标出可用堆区两端], new: true)
  unit(draw, (3.55, 2.2), (6.85, 3.0), small[`putch`\ 输出一个字符], new: true)
  unit(draw, (7.1, 2.2), (10.4, 3.0), small[`halt`\ 终止机器], new: true)
  content((10.6, 2.6), anchor: "west", small[与平台有关\ 的三样])
  for x in (1.65, 5.2, 8.75) { line((x, 3.4), (x, 3.0), stroke: 1pt + accent, mark: arrow(accent)) }

  unit(draw, (0, 0.7), (5.1, 1.8), small[`uart.c`：没有固件的那条路\ 直接读写 0x10000000 与 0x100000])
  unit(draw, (5.3, 0.7), (10.4, 1.8), small[`sbi.c`：前面有 OpenSBI 的那条路\ 用 `ecall` 请固件代劳])
  for x in (2.5, 7.9) { line((x, 2.2), (x, 1.8), stroke: 1pt + ink, mark: arrow(ink)) }
  content((5.2, 0.4), anchor: "north",
    small[换平台时上面两层一个字也不用改，只多写一份下面的实现。])
})
