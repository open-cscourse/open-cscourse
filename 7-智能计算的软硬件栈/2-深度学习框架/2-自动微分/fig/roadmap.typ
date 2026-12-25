// 7.2.2 自动微分的开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.22
  let bw = 3.18
  let gap = 0.50

  // 起点：承接 7.2.1 遗留痛点
  unit(draw, (0, 5.05), (W, 5.95),
    align(center)[*问题起点（承接 7.2.1 与 6.1.2）* \ #small[模型参数规模达数百万至千亿级，手写反向传播公式难以扩展且极易出错，框架须对任意张量程序自动求精确梯度]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  // 起点指向第一块
  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、求导方法排除], [*自动微分基本原理*],
      [排除手动、数值与符号微分 \ 将程序展开为有向无环图 \ 逐算子套规则并复用数值]),
    (1 * (bw + gap), [二、求导方向分工], [*前向与反向模式*],
      [引入雅可比矩阵与 JVP / VJP \ 对比输入输出维数不对称性 \ 阐明深度学习用反向模式的原因]),
    (2 * (bw + gap), [三、推广至张量运算], [*张量梯度与数值稳定*],
      [矩阵乘、逐元素与广播反向 \ Log-Sum-Exp 稳定 Softmax \ 融合算子自定义反向与高阶导]),
    (3 * (bw + gap), [四、落到框架系统], [*工程实现与显存权衡*],
      [元素库、算子重载与源码变换 \ 逆拓扑序遍历与梯度累加 \ 激活重计算（以计算换显存）]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.85), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  // 四块之间的递进箭头（真正的前后推导链条）
  let labels = ([确立\ 方向], [升维\ 张量], [落地\ 工程])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.90), (x_to - 0.04, 2.90), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  // 汇聚衔接 7.2.3
  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.85), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.52), anchor: "east", tiny[隐式计算图升格为一等对象])

  unit(draw, (0, 0.1), (W, 1.15),
    align(center)[*衔接 7.2.3 计算图与执行范式* \ #small[自动微分在前向执行中隐式构图并反向遍历；7.2.3 将讨论如何显式捕获整张计算图并兼顾动态易用与静态编译优化]],
    new: false, w: 0.85pt)
})
