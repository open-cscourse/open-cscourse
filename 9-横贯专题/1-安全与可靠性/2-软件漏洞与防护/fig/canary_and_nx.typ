#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：栈金丝雀哨兵核验
  content((4.1, 6.0), text(weight: "bold", fill: green_s)[编译期栈金丝雀哨兵核验])
  rbox(draw, (0.4, 4.5), (7.8, 5.5), [栈顶保存返回地址 `saved RIP`], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (0.4, 3.2), (7.8, 4.2), [随机金丝雀哨兵字 (`fs:0x28` 副本)], fill: green_bg, stroke_c: green_s)
  rbox(draw, (0.4, 1.9), (7.8, 2.9), [局部数组连续高向越界破坏哨兵], fill: orange_bg, stroke_c: orange_s)
  line((4.1, 2.9), (4.1, 3.2), stroke: 1.1pt + orange_s, mark: arr(orange_s))
  line((7.8, 3.7), (8.3, 3.7), (8.3, 0.9), (7.8, 0.9), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (0.4, 0.4), (7.8, 1.4), [返回前异或校验失配立即中止进程], fill: green_bg, stroke_c: green_s)

  // 右半部：硬件页表 NX 写异或执行
  content((13.3, 6.0), text(weight: "bold", fill: blue_s)[硬件页表写异或执行 (`NX` 位)])
  rbox(draw, (9.6, 4.5), (17.0, 5.5), [代码段页面 (只读可执行 `NX=0`)], fill: blue_bg, stroke_c: blue_s)
  line((13.3, 4.5), (13.3, 4.2), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (9.6, 3.2), (17.0, 4.2), [合法指令取指允许送入译码流水线], fill: green_bg, stroke_c: green_s)

  rbox(draw, (9.6, 1.9), (17.0, 2.9), [栈与堆数据页 (可读写禁执行 `NX=1`)], fill: orange_bg, stroke_c: orange_s)
  line((13.3, 1.9), (13.3, 1.4), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (9.6, 0.4), (17.0, 1.4), [跳入数据页取指触发硬件页故障中止], fill: green_bg, stroke_c: green_s)
})
