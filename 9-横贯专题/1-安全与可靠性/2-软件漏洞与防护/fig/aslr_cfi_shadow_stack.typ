#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：前向控制流完整性
  content((4.1, 6.0), text(weight: "bold", fill: blue_s)[前向控制流完整性 (间接调用)])
  rbox(draw, (0.4, 4.4), (7.8, 5.4), [间接调用指令 `call *rax`], fill: blue_bg, stroke_c: blue_s)
  line((4.1, 4.4), (4.1, 3.7), stroke: 1.0pt + blue_s, mark: arr(blue_s))
  rbox(draw, (0.4, 2.5), (7.8, 3.7), [校验入口标记与函数签名等价类], fill: green_bg, stroke_c: green_s)
  line((2.1, 2.5), (2.1, 1.7), stroke: 1.0pt + green_s, mark: arr(green_s))
  line((6.1, 2.5), (6.1, 1.7), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (0.4, 0.4), (3.8, 1.7), [合法入口\ 允许跳转], fill: green_bg, stroke_c: green_s)
  rbox(draw, (4.4, 0.4), (7.8, 1.7), [错位小配件\ 触发异常], fill: orange_bg, stroke_c: orange_s)

  // 右半部：后向硬件影子栈
  content((13.3, 6.0), text(weight: "bold", fill: green_s)[后向硬件影子栈 (函数返回)])
  rbox(draw, (9.4, 4.4), (17.2, 5.4), [`call` 指令向双栈同步压入返回地址], fill: blue_bg, stroke_c: blue_s)
  line((11.3, 4.4), (11.3, 3.7), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  line((15.3, 4.4), (15.3, 3.7), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (9.4, 2.4), (13.1, 3.7), [普通数据栈\ 溢出篡改地址], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (13.5, 2.4), (17.2, 3.7), [硬件只读影子栈\ 保留原返回地址], fill: green_bg, stroke_c: green_s)
  line((11.3, 2.4), (11.3, 1.7), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  line((15.3, 2.4), (15.3, 1.7), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (9.4, 0.4), (17.2, 1.7), [`ret` 硬件双栈弹出比对\ 地址失配立即触发 `#CP` 保护异常], fill: green_bg, stroke_c: green_s)
})
