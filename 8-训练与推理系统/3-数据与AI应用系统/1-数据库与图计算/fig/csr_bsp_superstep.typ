#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：CSR 平坦双数组
  rect((0.0, 0.0), (8.0, 6.8), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((4.0, 6.25), title-txt(blue-s)[CSR 压缩稀疏行双数组])

  rbox(draw, (0.4, 4.35), (7.6, 5.45), [`row_ptr` 偏移  `[0, 2, 3, 4, 5]`], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (0.4, 2.45), (7.6, 3.55), [`col_idx` 邻居  `[1, 2 | 2 | 0 | 2]`], fill: green-f, stroke-col: green-s)
  line((4.0, 4.35), (4.0, 3.55), stroke: 0.95pt + blue-s, mark: arr(blue-s))

  rbox(draw, (0.4, 0.45), (7.6, 1.75), [消除链表指针开销\ 局部性重编号提升缓存行顺序命中率], fill: white, stroke-col: blue-s)

  // 右栏：BSP 超步迭代
  rect((8.8, 0.0), (17.0, 6.8), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((12.9, 6.25), title-txt(green-s)[BSP 整体同步并行超步循环])

  rbox(draw, (9.4, 4.55), (16.4, 5.55), [1. 活跃顶点并行执行局部 `compute`], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.4, 2.65), (16.4, 3.65), [2. 本地消息预合并（Combiner 浓缩）], fill: green-f, stroke-col: green-s)
  rbox(draw, (9.4, 0.65), (16.4, 1.75), [3. 全局同步屏障收齐消息迈入下一超步], fill: orange-f, stroke-col: orange-s)

  line((12.9, 4.55), (12.9, 3.65), stroke: 0.95pt + blue-s, mark: arr(blue-s))
  line((12.9, 2.65), (12.9, 1.75), stroke: 0.95pt + green-s, mark: arr(green-s))
  line((16.4, 1.2), (16.75, 1.2), stroke: 0.85pt + orange-s)
  line((16.75, 1.2), (16.75, 5.05), stroke: 0.85pt + orange-s)
  line((16.75, 5.05), (16.4, 5.05), stroke: 0.85pt + orange-s, mark: arr(orange-s))
})
