// 第 3 步：链接脚本把运行地址与装载地址分开。左边是映像装进内存时的样子，
// 右边是程序开始运行之后该有的样子，蓝色是入口代码要补做的两件事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.6), anchor: "south-west", small[映像刚装进内存时（装载地址）])
  unit(draw, (0, 4.0), (3.6, 5.5), small[`.text`\ `_image_start` = 0x80000000])
  unit(draw, (0, 3.2), (3.6, 4.0), small[`.rodata`])
  unit(draw, (0, 2.4), (3.6, 3.2), small[`.data` 的那 24 个字节\ `_data_lma` = 0x80000520], new: true)
  content((1.8, 2.1), anchor: "north", small[映像到此为止，再往后\ 文件里什么也没有])

  content((6.0, 5.6), anchor: "south-west", small[程序跑起来之后（运行地址）])
  unit(draw, (6.0, 4.0), (9.8, 5.5), small[`.text`\ 0x80000000])
  unit(draw, (6.0, 3.2), (9.8, 4.0), small[`.rodata`])
  unit(draw, (6.0, 2.4), (9.8, 3.2), small[`.data`\ `_data_start` = 0x80100000], new: true)
  unit(draw, (6.0, 1.4), (9.8, 2.4), small[`.bss`，入口把它整段清零\ `_bss_start` = 0x80100018], new: true)
  unit(draw, (6.0, 0.6), (9.8, 1.4), small[16 KiB 的栈\ `_stack_top` = 0x80104430], new: true)
  content((10.0, 1.0), anchor: "west", small[`sp` 从这里\ 往下长])

  line((3.6, 2.8), (4.6, 2.8), (4.6, 2.8), (6.0, 2.8), stroke: 1.2pt + accent, mark: arrow(accent))
  content((4.8, 2.9), anchor: "south", small(text(fill: accent)[搬过去]))
  content((4.8, 2.0), anchor: "north", small[`.data` 在\ 两处各有\ 一个地址])
})
