// 部分等价图变换（PET）合并异构多分支并自动合成轻量校正算子的机理。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧异构多分支原图
  box-node(draw, (0.0, 2.2), (2.5, 3.8),
    [共享输入\ 特征图 X],
    fill-c: slate-f, stroke-c: slate-s)

  line((2.5, 3.3), (3.3, 4.3), stroke: 0.85pt + slate-s, mark: arrow(slate-s))
  line((2.5, 2.7), (3.3, 1.7), stroke: 0.85pt + slate-s, mark: arrow(slate-s))

  box-node(draw, (3.3, 3.6), (6.8, 5.0),
    [1x1 卷积支路\ 无边界零填充],
    fill-c: slate-f, stroke-c: slate-s)

  box-node(draw, (3.3, 1.0), (6.8, 2.4),
    [3x3 卷积支路\ 带边界零填充],
    fill-c: slate-f, stroke-c: slate-s)

  // 转向部分等价打包合并
  line((6.8, 4.3), (7.9, 3.4), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((6.8, 1.7), (7.9, 2.6), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  // 中间部分等价高吞吐算子与输出子域对比
  rect((7.9, 0.7), (12.8, 5.3), radius: 0.16, fill: orange-f, stroke: 0.9pt + orange-s)
  content((10.35, 4.82), anchor: "center", text(fill: orange-s)[部分等价批量合并算子])
  content((10.35, 4.18), anchor: "center", text(size: 7.6pt, fill: orange-s)[外围冗余或边框残差区])

  box-node(draw, (8.55, 1.25), (12.15, 3.65),
    [核心有效下标子域\ 与原双支路严格相等],
    fill-c: green-f, stroke-c: green-s)

  // 右侧自动合成校正算子
  line((12.8, 3.0), (13.7, 3.0), stroke: 0.95pt + green-s, mark: arrow(green-s))

  box-node(draw, (13.7, 1.5), (17.5, 4.5),
    [自动合成轻量校正算子\ \ 零拷贝切片提取\ 或窄边框残差补偿\ \ 恢复端到端严格等价],
    fill-c: blue-f, stroke-c: blue-s)
})
