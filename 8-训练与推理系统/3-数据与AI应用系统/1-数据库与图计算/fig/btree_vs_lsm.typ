#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：B+ 树
  rect((0.0, 0.0), (8.0, 7.5), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((4.0, 6.95), title-txt(blue-s)[B+ 树（读优原地页更新）])

  rbox(draw, (0.9, 5.15), (7.1, 6.25), [常驻内存内部路由页（高扇出）], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (0.4, 3.1), (3.85, 4.35), [16 KiB 叶子页 A\ 双向有序链表], fill: green-f, stroke-col: green-s)
  rbox(draw, (4.15, 3.1), (7.6, 4.35), [16 KiB 叶子页 B\ 原地随机覆写], fill: orange-f, stroke-col: orange-s)
  line((3.0, 5.15), (2.1, 4.35), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((5.0, 5.15), (5.85, 4.35), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((3.85, 3.72), (4.15, 3.72), stroke: 0.8pt + green-s)

  rbox(draw, (0.4, 0.45), (7.6, 2.2), [点查单次读盘，范围扫描高效\ 随机改写刷 16 KiB 整页并触发分裂], fill: white, stroke-col: orange-s)

  // 右栏：LSM-Tree
  rect((8.8, 0.0), (17.2, 7.5), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((13.0, 6.95), title-txt(green-s)[LSM-Tree（写优追加合并）])

  rbox(draw, (9.2, 5.15), (13.3, 6.25), [顺序 WAL + `MemTable`], fill: green-f, stroke-col: green-s)
  rbox(draw, (13.6, 5.15), (16.8, 6.25), [内存布隆过滤器], fill: orange-f, stroke-col: orange-s)

  rbox(draw, (9.2, 3.55), (16.8, 4.55), [L0 / L1 不可变 SSTable（整块顺序刷盘）], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.2, 2.05), (16.8, 3.05), [L2 底层 SSTable（后台归并去重与清墓碑）], fill: blue-f, stroke-col: blue-s)
  line((11.25, 5.15), (11.25, 4.55), stroke: 0.9pt + green-s, mark: arr(green-s))
  line((13.0, 3.55), (13.0, 3.05), stroke: 0.9pt + blue-s, mark: arr(blue-s))

  rbox(draw, (9.2, 0.45), (16.8, 1.55), [随机写转顺序写，布隆剪枝 99% 空查], fill: green-f, stroke-col: green-s)
})
