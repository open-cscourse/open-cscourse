#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 1.8), (3.2, 3.4), [无序三维点云\ #small[$N$ 个坐标与特征]], sc: grey-s, fc: grey-f)

  // 上方细粒度点分支
  card(draw, (4.8, 3.3), (11.8, 4.9), [细粒度点分支运行逐点 MLP\ #small[无近邻搜索，$O(N)$ 顺序合并访存]], sc: blue-s, fc: blue-f)
  line((1.6, 3.4), (1.6, 4.1), (4.8, 4.1), stroke: 0.9pt + blue-s, mark: arrow(blue-s))

  // 下方粗粒度体素分支
  card(draw, (3.8, 0.3), (6.7, 1.9), [网格体素化\ #small[$32^3$ 低分辨率]], sc: orange-s, fc: orange-f)
  card(draw, (7.2, 0.3), (10.1, 1.9), [规整三维卷积\ #small[聚合局部邻域]], sc: green-s, fc: green-f)
  card(draw, (10.6, 0.3), (13.5, 1.9), [三线性插值\ #small[反体素化回点集]], sc: orange-s, fc: orange-f)

  line((1.6, 1.8), (1.6, 1.1), (3.8, 1.1), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((6.7, 1.1), (7.2, 1.1), stroke: 0.85pt + green-s, mark: arrow(green-s))
  line((10.1, 1.1), (10.6, 1.1), stroke: 0.85pt + orange-s, mark: arrow(orange-s))

  // 汇合输出
  card(draw, (13.7, 2.3), (17.0, 3.9), [双路特征相加\ #small[保边缘免随机访存]], sc: blue-s, fc: blue-f)
  line((11.8, 4.1), (15.35, 4.1), (15.35, 3.9), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((13.5, 1.1), (15.35, 1.1), (15.35, 2.3), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
})
