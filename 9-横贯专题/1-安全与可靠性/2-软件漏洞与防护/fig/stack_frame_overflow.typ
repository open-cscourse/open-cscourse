#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧地址坐标轴
  content((0.9, 6.3), text(weight: "bold", fill: slate_s)[高地址])
  line((0.9, 5.8), (0.9, 1.2), stroke: 1.0pt + slate_s, mark: arr(slate_s))
  content((0.9, 3.6), box(fill: white, inset: 2pt, small[压栈方向]))
  content((0.9, 0.8), text(weight: "bold", fill: slate_s)[低地址])

  // 左列：正常调用栈帧
  content((5.3, 7.0), text(weight: "bold", fill: blue_s)[正常调用栈帧])
  rbox(draw, (2.2, 5.4), (8.4, 6.4), [调用者栈帧参数区], fill: slate_bg, stroke_c: slate_s)
  rbox(draw, (2.2, 4.2), (8.4, 5.2), [返回地址 `saved RIP` (`0x4012a8`)], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (2.2, 3.0), (8.4, 4.0), [旧帧基址 `saved RBP` (8 B)], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (2.2, 0.7), (8.4, 2.8), [局部字节数组 `buf[0..63]`\ 低地址起向高地址递增], fill: slate_bg, stroke_c: slate_s)

  // 中间越界写入方向箭头
  line((9.4, 1.0), (9.4, 4.9), stroke: 1.2pt + orange_s, mark: arr(orange_s))
  content((9.4, 5.5), small(text(fill: orange_s, weight: "bold")[高向越界]))

  // 右列：越界写入劫持栈帧
  content((13.5, 7.0), text(weight: "bold", fill: orange_s)[越界写入劫持栈帧])
  rbox(draw, (10.4, 5.4), (16.6, 6.4), [调用者栈帧参数区], fill: slate_bg, stroke_c: slate_s)
  rbox(draw, (10.4, 4.2), (16.6, 5.2), [覆写 `RIP` 为 `&buf[0]`], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (10.4, 3.0), (16.6, 4.0), [越界字节覆盖 `saved RBP`], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (10.4, 0.7), (16.6, 2.8), [攻击者注入外壳机器码\ 填满 `buf[0..63]` (64 B)], fill: orange_bg, stroke_c: orange_s)

  // 右侧 ret 跳转回环
  line((16.6, 4.7), (17.4, 4.7), (17.4, 1.75), (16.6, 1.75), stroke: 1.2pt + orange_s, mark: arr(orange_s))
  content((13.5, 0.15), small(text(fill: orange_s)[函数尾声 `ret` 弹出覆写地址跳入栈区取指]))
})
