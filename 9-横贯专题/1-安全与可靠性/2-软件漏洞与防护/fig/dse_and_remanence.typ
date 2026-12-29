#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：结构体字节对齐填充空洞残留
  content((8.8, 6.0), text(weight: "bold", fill: orange_s)[结构体字节对齐填充空洞残留泄露 (16 B)])
  rbox(draw, (0.4, 4.1), (3.8, 5.4), [`tag` (1 B)\ 已显式赋值], fill: blue_bg, stroke_c: blue_s)
  rbox(draw, (3.8, 4.1), (10.8, 5.4), [未命名对齐填充空洞 (7 B)\ 残留旧栈帧密钥与内核指针], fill: orange_bg, stroke_c: orange_s)
  rbox(draw, (10.8, 4.1), (17.2, 5.4), [`session_id` (8 B)\ 已显式赋值], fill: blue_bg, stroke_c: blue_s)

  // 下半部：编译器死存储消除对比安全清零原语
  content((8.8, 3.2), text(weight: "bold", fill: blue_s)[敏感密钥清零与编译器死存储消除防护])

  rbox(draw, (0.4, 1.7), (5.4, 2.7), [返回前普通 `memset`], fill: slate_bg, stroke_c: slate_s)
  line((5.4, 2.2), (6.2, 2.2), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (6.2, 1.7), (11.4, 2.7), [`-O2` 判定死存储并删去], fill: orange_bg, stroke_c: orange_s)
  line((11.4, 2.2), (12.2, 2.2), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (12.2, 1.7), (17.2, 2.7), [栈内存明文密钥残留], fill: orange_bg, stroke_c: orange_s)

  rbox(draw, (0.4, 0.4), (5.4, 1.4), [调用 `explicit_bzero`], fill: green_bg, stroke_c: green_s)
  line((5.4, 0.9), (6.2, 0.9), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (6.2, 0.4), (11.4, 1.4), [内存屏障阻断优化删除], fill: green_bg, stroke_c: green_s)
  line((11.4, 0.9), (12.2, 0.9), stroke: 1.0pt + green_s, mark: arr(green_s))
  rbox(draw, (12.2, 0.4), (17.2, 1.4), [物理内存逐字节刷零], fill: green_bg, stroke_c: green_s)
})
