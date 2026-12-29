#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：行式存储页
  rect((0.0, 0.0), (7.8, 7.2), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((3.9, 6.65), title-txt(blue-s)[行式分槽数据页（OLTP 点查整行）])

  rbox(draw, (0.4, 4.9), (7.4, 6.0), [第 1 行  `id` | `domain` | `tokens` | `body`], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (0.4, 3.6), (7.4, 4.7), [第 2 行  `id` | `domain` | `tokens` | `body`], fill: white, stroke-col: gray-s)
  rbox(draw, (0.4, 2.3), (7.4, 3.4), [第 3 行  `id` | `domain` | `tokens` | `body`], fill: white, stroke-col: gray-s)

  rbox(draw, (0.4, 0.4), (7.4, 1.75), [点查单行仅读 1 页\ 列聚合时缓存行混入无关宽列], fill: orange-f, stroke-col: orange-s)
  line((3.9, 2.3), (3.9, 1.75), stroke: 0.9pt + orange-s, mark: arr(orange-s))

  // 右栏：列式存储块
  rect((8.8, 0.0), (16.8, 7.2), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((12.8, 6.65), title-txt(green-s)[列式压缩数据块（OLAP 批扫描）])

  rbox(draw, (9.15, 2.45), (10.75, 6.0), [`id` 列\ 跳过], fill: white, stroke-col: gray-s)
  rbox(draw, (10.95, 2.45), (12.85, 6.0), [`domain`\ 游程压缩], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (13.05, 2.45), (14.85, 6.0), [`tokens`\ 连续紧凑], fill: green-f, stroke-col: green-s)
  rbox(draw, (15.05, 2.45), (16.45, 6.0), [`body`\ 跳过], fill: white, stroke-col: gray-s)

  rbox(draw, (9.2, 0.4), (16.4, 1.75), [仅载入目标列，SIMD 单周期并行归约], fill: green-f, stroke-col: green-s)
  line((11.9, 2.45), (11.9, 1.75), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((13.95, 2.45), (13.95, 1.75), stroke: 0.9pt + green-s, mark: arr(green-s))
})
