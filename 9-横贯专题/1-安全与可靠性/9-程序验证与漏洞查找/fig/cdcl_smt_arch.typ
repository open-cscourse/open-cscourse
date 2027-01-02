// DPLL(T) / CDCL(T) 布尔冲突学习耦合理论求解与反证裁决架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", text(fill: ink)[CDCL(T) / DPLL(T) 自动定理证明求解器与反证裁决架构])

  // 左侧取反查询
  boxnode(draw, (0.4, 2.0), (4.0, 6.2),
    small(text(fill: blue)[反证取反查询\ 待证验证条件 $"VC"$\ 构造公式 $not "VC"$\ 搜寻违约赋值]),
    bg: blue_bg, c: blue)
  line((4.0, 4.8), (4.9, 5.4), stroke: 0.85pt + blue, mark: arrow(blue))

  // 中间上部：布尔 CDCL 内核
  boxnode(draw, (4.9, 4.6), (12.3, 7.1),
    small(text(fill: orange)[布尔 CDCL 搜索内核\ 决策赋值 -> 单元传播\ 冲突分析学习子句 -> 跨层回跳]),
    bg: orange_bg, c: orange)

  // 中间下部：理论求解器
  boxnode(draw, (4.9, 0.55), (12.3, 3.05),
    small(text(fill: blue)[领域理论求解器（Theory Solvers）\ 定长位向量（位爆破） · 数组读写\ 线性整数算术（Z3 / cvc5）]),
    bg: white, c: blue)

  // 双向耦合箭头
  line((7.3, 4.6), (7.3, 3.05), stroke: 0.85pt + orange, mark: arrow(orange))
  content((6.0, 3.82), anchor: "center", tiny(text(fill: orange)[部分布尔赋值]))

  line((9.9, 3.05), (9.9, 4.6), stroke: 0.85pt + blue, mark: arrow(blue))
  content((11.2, 3.82), anchor: "center", tiny(text(fill: blue)[理论冲突子句]))

  // 右侧裁决出口
  line((12.3, 5.85), (13.3, 5.85), stroke: 0.85pt + green, mark: arrow(green))
  boxnode(draw, (13.3, 4.6), (17.2, 7.1),
    small(text(fill: green)[不可满足（UNSAT）\ 全输入空间无解\ $"VC"$ 恒真得证]),
    bg: green_bg, c: green)

  line((12.3, 1.8), (13.3, 1.8), stroke: 0.85pt + redc, mark: arrow(redc))
  boxnode(draw, (13.3, 0.55), (17.2, 3.05),
    small(text(fill: redc)[可满足（SAT）\ 输出赋值模型\ 直接复现反例]),
    bg: red_bg, c: redc)
})
