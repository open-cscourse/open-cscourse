// 第 3 步：向内核要内存的两条路。小请求从堆上切，堆不够了就用 brk 把边界往上推；
// 大请求由 malloc 直接 mmap 一段独立映射。分界由 ../code/m3.c 二分测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0, 3.2), (2.6, 3.9), tiny[用户程序调用 malloc(n)])
  unit(draw, (0, 1.9), (2.6, 2.6), tiny[n 小于 131049 字节], new: true)
  unit(draw, (3.6, 1.9), (6.4, 2.6), tiny[n 不小于 131049 字节], new: true)
  line((1.3, 3.2), (1.3, 2.9), stroke: 0.7pt + ink)
  line((1.3, 2.9), (1.3, 2.6), stroke: 0.7pt + ink, mark: arrow(ink))
  line((1.3, 2.9), (5.0, 2.9), (5.0, 2.6), stroke: 0.7pt + ink, mark: arrow(ink))
  content((1.3, 1.78), anchor: "north", tiny[从堆上切一块给它])
  content((5.0, 1.78), anchor: "north", tiny[直接向内核要一段映射])
  unit(draw, (0.3, 0.6), (2.3, 1.2), tiny[brk / sbrk], new: true)
  unit(draw, (4.0, 0.6), (6.0, 1.2), tiny[mmap], new: true)
  line((1.3, 1.45), (1.3, 1.2), stroke: 0.7pt + accent, mark: arrow(accent))
  line((5.0, 1.45), (5.0, 1.2), stroke: 0.7pt + accent, mark: arrow(accent))
  // 地址空间
  let y = -1.6
  unit(draw, (0, y), (3.0, y + 0.7), tiny[[heap]，一次推 132 KiB])
  unit(draw, (3.6, y), (5.8, y + 0.7), tiny[1040K 匿名映射], new: true)
  unit(draw, (6.1, y), (8.3, y + 0.7), tiny[144K 匿名映射], new: true)
  line((1.3, 0.6), (1.3, y + 0.7), stroke: 0.7pt + accent, mark: arrow(accent))
  line((5.0, 0.6), (5.0, y + 0.7), stroke: 0.7pt + accent, mark: arrow(accent))
  line((5.0, 0.3), (7.2, 0.3), (7.2, y + 0.7), stroke: 0.7pt + accent, mark: arrow(accent))
  content((0, y - 0.2), anchor: "north-west", small[brk 推的是一条边界，mmap 要来的每一段互不相干。])
})
