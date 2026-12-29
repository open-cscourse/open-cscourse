#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧 RSP 推进箭头
  content((0.8, 6.0), text(weight: "bold", fill: orange_s)[`RSP`])
  line((0.8, 1.2), (0.8, 5.6), stroke: 1.1pt + orange_s, mark: arr(orange_s))

  // 左列：数据栈伪造栈槽
  content((4.9, 6.6), text(weight: "bold", fill: orange_s)[数据栈伪造栈槽 (可读写 `NX=1`)])
  rbox(draw, (1.6, 5.0), (8.2, 6.0), [槽 4 存小配件 3 (`0x7f803890`)], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (1.6, 3.9), (8.2, 4.9), [槽 3 存系统调用号 `0x3b`], fill: slate_bg, stroke_c: slate_s)
  rbox(draw, (1.6, 2.8), (8.2, 3.8), [槽 2 存小配件 2 (`0x7f802450`)], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (1.6, 1.7), (8.2, 2.7), [槽 1 存字符串指针 `"/bin/sh"`], fill: slate_bg, stroke_c: slate_s)
  rbox(draw, (1.6, 0.6), (8.2, 1.6), [覆写 `RIP` 为小配件 1 (`0x7f801020`)], fill: orange_bg, stroke_c: orange_s)

  // 右列：共享库既有可执行代码页
  content((13.8, 6.6), text(weight: "bold", fill: blue_s)[共享库代码页 (只读可执行 `NX=0`)])
  rbox(draw, (10.4, 4.8), (17.2, 5.9), [小配件 3 (`syscall`)\ 陷入内核执行系统调用], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (10.4, 2.8), (17.2, 3.9), [小配件 2 (`pop rax ; ret`)\ 装填调用号并弹出下一地址], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (10.4, 0.7), (17.2, 1.8), [小配件 1 (`pop rdi ; ret`)\ 装填参数并弹出下一地址], fill: blue_bg, stroke_c: blue_s)

  // 接力跳转箭头
  line((8.2, 1.1), (10.4, 1.15), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  line((10.4, 1.5), (8.2, 3.15), stroke: (paint: blue_s, thickness: 0.95pt, dash: "dashed"), mark: arr(blue_s))
  line((8.2, 3.4), (10.4, 3.3), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  line((10.4, 3.65), (8.2, 5.35), stroke: (paint: blue_s, thickness: 0.95pt, dash: "dashed"), mark: arr(blue_s))
  line((8.2, 5.6), (10.4, 5.4), stroke: 1.0pt + orange_s, mark: arr(orange_s))
})
