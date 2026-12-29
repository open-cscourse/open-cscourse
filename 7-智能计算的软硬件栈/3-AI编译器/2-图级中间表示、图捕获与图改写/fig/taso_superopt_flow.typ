// 搜索式图超优化（TASO）的自动规则生成双阶段验证与全局搜索流水线。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上层离线规则自动发现与形式证明
  box-node(draw, (0.0, 3.4), (5.0, 5.2),
    [有界候选子图枚举\ 基于算子规范展开数万图],
    fill-c: slate-f, stroke-c: slate-s)

  line((5.0, 4.3), (6.1, 4.3), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  box-node(draw, (6.1, 3.4), (11.5, 5.2),
    [随机指纹快速过滤\ 小输入数值分桶筛除逾 99.99%],
    fill-c: orange-f, stroke-c: orange-s)

  line((11.5, 4.3), (12.5, 4.3), stroke: 0.9pt + blue-s, mark: arrow(blue-s))

  box-node(draw, (12.5, 3.4), (17.5, 5.2),
    [SMT 求解器形式证明\ 一阶公理证任意符号维等价],
    fill-c: blue-f, stroke-c: blue-s)

  // 向下汇入在线编译期搜索
  line((15.0, 3.4), (15.0, 2.55), (8.8, 2.55), (8.8, 2.0), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  content((12.1, 2.85), anchor: "center", text(size: 7.6pt, fill: blue-s)[沉淀数百条经形式验证的替换规则库])

  // 下层在线图改写全局搜索
  box-node(draw, (0.0, 0.4), (3.8, 2.0),
    [待优化目标计算图],
    fill-c: slate-f, stroke-c: slate-s)

  line((3.8, 1.2), (4.8, 1.2), stroke: 0.9pt + green-s, mark: arrow(green-s))

  box-node(draw, (4.8, 0.4), (12.8, 2.0),
    [硬件实测代价回溯搜索或 e-graph 等价饱和\ 容许短暂过渡态，规避贪心遍序干扰],
    fill-c: green-f, stroke-c: green-s)

  line((12.8, 1.2), (13.8, 1.2), stroke: 0.9pt + green-s, mark: arrow(green-s))

  box-node(draw, (13.8, 0.4), (17.5, 2.0),
    [全局低延迟计算图],
    fill-c: green-f, stroke-c: green-s)
})
