// 变长序列输入下静态形状特化、离散分桶填充与符号维度守卫的编译缓存对比。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧变长请求流
  box-node(draw, (0.0, 1.2), (3.6, 5.2),
    [变长词元请求流\ \ L = 1\ L = 17\ L = 190\ L = 500],
    fill-c: slate-f, stroke-c: slate-s)

  // 路线 1 静态形状特化
  line((3.6, 4.4), (4.8, 5.3), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  box-node(draw, (4.8, 4.6), (10.6, 6.0),
    [静态精确形状特化\ 守卫绑定精确长度 L == 17],
    fill-c: orange-f, stroke-c: orange-s)
  line((10.6, 5.3), (11.6, 5.3), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  box-node(draw, (11.6, 4.6), (17.4, 6.0),
    [每次长度变化均重编译\ 引发重编译风暴],
    fill-c: orange-f, stroke-c: orange-s)

  // 路线 2 分桶填充特化
  line((3.6, 3.2), (4.8, 3.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  box-node(draw, (4.8, 2.5), (10.6, 3.9),
    [离散分桶填充特化\ 向上补齐至 128、256、512 桶],
    fill-c: blue-f, stroke-c: blue-s)
  line((10.6, 3.2), (11.6, 3.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  box-node(draw, (11.6, 2.5), (17.4, 3.9),
    [收敛为有限份对齐产物\ 兼顾硬件内存对齐],
    fill-c: blue-f, stroke-c: blue-s)

  // 路线 3 符号形状不等式守卫
  line((3.6, 2.0), (4.8, 1.1), stroke: 0.85pt + green-s, mark: arrow(green-s))
  box-node(draw, (4.8, 0.4), (10.6, 1.8),
    [符号形状不等式守卫\ 区分广播 s0 == 1 与常规 s0 >= 2],
    fill-c: green-f, stroke-c: green-s)
  line((10.6, 1.1), (11.6, 1.1), stroke: 0.85pt + green-s, mark: arrow(green-s))
  box-node(draw, (11.6, 0.4), (17.4, 1.8),
    [仅编译两份动态产物\ 覆盖任意长度变长流],
    fill-c: green-f, stroke-c: green-s)
})
