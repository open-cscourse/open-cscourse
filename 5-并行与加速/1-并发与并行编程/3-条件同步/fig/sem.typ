// 第 4 步：两个计数信号量。empty 数空槽，fill 数已放进去的元素，钥匙沿着这个圈走。
// 蓝色是这一步替换掉条件变量的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0.0, 1.55), (1.7, 2.25), [生产者])
  unit(draw, (8.3, 1.55), (10.0, 2.25), [消费者])
  unit(draw, (3.3, 3.1), (6.7, 3.75), tiny[`empty` 信号量：空槽个数], new: true)
  unit(draw, (3.3, 0.05), (6.7, 0.7), tiny[`fill` 信号量：元素个数], new: true)
  unit(draw, (3.5, 1.6), (6.5, 2.2), tiny[环形缓冲，由一把互斥量保护])
  // 钥匙沿着这个圈走
  line((3.25, 3.4), (1.6, 3.4), (0.85, 2.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.2, 3.5), anchor: "south-east", tiny(text(fill: accent)[`P(empty)` 取走一个空槽]))
  line((0.85, 1.5), (1.6, 0.38), (3.25, 0.38), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.2, 0.28), anchor: "north-east", tiny(text(fill: accent)[`V(fill)` 多出一个元素]))
  line((6.75, 0.38), (8.4, 0.38), (9.15, 1.5), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.8, 0.28), anchor: "north-west", tiny(text(fill: accent)[`P(fill)` 取走一个元素]))
  line((9.15, 2.3), (8.4, 3.4), (6.75, 3.4), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.8, 3.5), anchor: "south-west", tiny(text(fill: accent)[`V(empty)` 还回一个空槽]))
  // 数据本身的流向
  line((1.75, 1.9), (3.45, 1.9), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"),
    mark: arrow(ink))
  line((6.55, 1.9), (8.25, 1.9), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"),
    mark: arrow(ink))
  content((0.0, -0.3), anchor: "north-west", small[
    `empty` 初值是容量 8，`fill` 初值是 0。实测结果与条件变量版一致，跑完之后两者之和回到 8。])
})
