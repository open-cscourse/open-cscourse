#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((3.7, 6.75), title-txt[变长因果降序动态调度])
  rect((0.0, 0.0), (7.4, 6.35), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  rbox(draw, (0.45, 4.70), (6.95, 5.95), [按有效键值块数降序入队\ #small[重块优先出队并发执行]], fill: blue-f, stroke: blue-s)
  line((3.7, 4.70), (3.7, 4.00), stroke: 0.85pt + green-s, mark: arr(green-s))

  content((1.15, 3.35), small[核心 1])
  rbox(draw, (1.85, 2.90), (5.05, 3.80), small[重块（8 步）], fill: orange-f, stroke: orange-s)
  rbox(draw, (5.15, 2.90), (6.95, 3.80), small[轻块（2）], fill: green-f, stroke: green-s)

  content((1.15, 2.15), small[核心 2])
  rbox(draw, (1.85, 1.70), (4.45, 2.60), small[中块（6 步）], fill: orange-f, stroke: orange-s)
  rbox(draw, (4.55, 1.70), (6.95, 2.60), small[中块（4 步）], fill: green-f, stroke: green-s)

  rbox(draw, (0.45, 0.40), (6.95, 1.35), small[轻块在尾声填平各核心完工时间差], fill: white, stroke: green-s)

  content((12.3, 6.75), title-txt[分页块稀疏键值缓存跳块])
  rect((8.2, 0.0), (16.4, 6.35), radius: 0.15, fill: gray-f, stroke: 0.8pt + blue-s)

  rbox(draw, (8.55, 4.85), (10.35, 5.90), small[页 0\ 锚点], fill: green-f, stroke: green-s)
  rbox(draw, (10.50, 4.85), (12.20, 5.90), small[页 1\ 跳过], fill: white, stroke: gray-s, w: 0.6pt)
  rbox(draw, (12.35, 4.85), (14.15, 5.90), small[页 2\ 高分], fill: green-f, stroke: green-s)
  rbox(draw, (14.30, 4.85), (16.05, 5.90), small[页 3\ 近期], fill: green-f, stroke: green-s)

  line((12.3, 4.85), (12.3, 4.15), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  rbox(draw, (8.55, 2.55), (16.05, 4.15), [摘要粗筛活跃页表 `[0, 2, 3]`\ #small[粒度对齐分块宽度 $B_c$]], fill: orange-f, stroke: orange-s)
  line((12.3, 2.55), (12.3, 1.90), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  rbox(draw, (8.55, 0.40), (16.05, 1.90), [整页跳过无关块\ #small[页内保持合并访存与矩阵乘]], fill: blue-f, stroke: blue-s)
})
