#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 阶段 1
  content((2.8, 5.7), text(weight: "bold", fill: blue_s)[1. 释放对象留悬垂指针])
  rbox(draw, (0.3, 4.1), (5.3, 5.1), [业务模块残留指针 `obj_ptr`], fill: blue_bg, stroke_c: blue_s)
  line((2.8, 4.1), (2.8, 3.3), stroke: 1.0pt + blue_s, mark: arr(blue_s))
  rbox(draw, (0.3, 1.9), (5.3, 3.3), [已释放 64 B 对象堆槽\ 头 8 B 为原虚表指针 `vptr`], fill: slate_bg, stroke_c: slate_s)
  line((2.8, 1.9), (2.8, 1.3), stroke: 1.0pt + slate_s, mark: arr(slate_s))
  rbox(draw, (0.3, 0.3), (5.3, 1.3), [归还至同尺寸空闲链表], fill: slate_bg, stroke_c: slate_s)

  line((5.4, 2.6), (6.1, 2.6), stroke: 1.1pt + slate_s, mark: arr(slate_s))

  // 阶段 2
  content((8.7, 5.7), text(weight: "bold", fill: orange_s)[2. 同尺寸分配覆写槽位])
  rbox(draw, (6.2, 4.1), (11.2, 5.1), [外部可控输入申请 64 B], fill: orange_bg, stroke_c: orange_s)
  line((8.7, 4.1), (8.7, 3.3), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (6.2, 1.9), (11.2, 3.3), [分配器复用同一堆槽地址\ 头 8 B 写入伪造 `vptr`], fill: orange_bg, stroke_c: orange_s)
  line((8.7, 1.9), (8.7, 1.3), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (6.2, 0.3), (11.2, 1.3), [指向攻击者伪造函数表], fill: orange_bg, stroke_c: orange_s)

  line((11.3, 2.6), (12.0, 2.6), stroke: 1.1pt + orange_s, mark: arr(orange_s))

  // 阶段 3
  content((14.6, 5.7), text(weight: "bold", fill: orange_s)[3. 悬垂调用劫持控制流])
  rbox(draw, (12.1, 4.1), (17.1, 5.1), [经旧 `obj_ptr` 调用虚函数], fill: blue_bg, stroke_c: blue_s)
  line((14.6, 4.1), (14.6, 3.3), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (12.1, 1.9), (17.1, 3.3), [解引用已被掉包的 `vptr`\ 查伪造表取恶意目标地址], fill: orange_bg, stroke_c: orange_s)
  line((14.6, 1.9), (14.6, 1.3), stroke: 1.0pt + orange_s, mark: arr(orange_s))
  rbox(draw, (12.1, 0.3), (17.1, 1.3), [间接调用跳入攻击者目标], fill: orange_bg, stroke_c: orange_s)
})
