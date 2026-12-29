#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.9), (3.6, 4.45), [局部编辑后输入\ #small[$X_"edit"$]], sc: blue-s, fc: blue-f)
  card(draw, (0.0, 0.5), (3.6, 2.05), [原图输入张量\ #small[$X_"orig"$]], sc: grey-s, fc: grey-f)

  card(draw, (4.4, 2.9), (8.3, 4.45), [收集非零差分活跃块\ #small[$Delta X = X_"edit" - X_"orig"$]], sc: orange-s, fc: orange-f)
  line((3.6, 3.68), (4.4, 3.68), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  line((3.6, 1.28), (4.0, 1.28), (4.0, 3.4), (4.4, 3.4), stroke: 0.85pt + grey-s, mark: arrow(grey-s))

  card(draw, (9.0, 2.9), (12.6, 4.45), [紧凑小批次稠密卷积\ #small[仅算增量 $W * Delta X$]], sc: green-s, fc: green-f)
  line((8.3, 3.68), (9.0, 3.68), stroke: 0.85pt + green-s, mark: arrow(green-s))

  card(draw, (5.4, 0.5), (11.6, 2.05), [预存原图激活缓存\ #small[$Y_"orig" = W * X_"orig" + b$（静态背景免重算）]], sc: grey-s, fc: grey-f)

  card(draw, (13.3, 1.7), (16.7, 3.25), [散布累加还原输出\ #small[$Y_"orig" + W * Delta X$]], sc: blue-s, fc: blue-f)
  line((12.6, 3.68), (15.0, 3.68), (15.0, 3.25), stroke: 0.9pt + green-s, mark: arrow(green-s))
  line((11.6, 1.28), (15.0, 1.28), (15.0, 1.7), stroke: 0.9pt + grey-s, mark: arrow(grey-s))
})
