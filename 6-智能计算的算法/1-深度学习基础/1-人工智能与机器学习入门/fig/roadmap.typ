// 6.1.1 人工智能与机器学习入门开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.30
  let gap = 0.60
  let W = 3 * bw + 2 * gap  // 14.10 cm

  unit(draw, (0, 5.10), (W, 6.08),
    align(center)[*问题起点（承接第 1 至 5 章计算机系统与并行加速基础）*\
      #small[高维视觉、语音与自然语言规律难以人工穷举为显式分支规则，计算范式由此转向从样本数据中自动拟合统计模型]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立学习范式], [*任务分类与经验风险最小化*],
      [符号规则转向统计表示学习 \ 数据、算法与算力协同演进 \ 监督、自监督与强化学习框架 \ 假设空间与经验风险最小化]),
    (1 * (bw + gap), [二、求解线性模型], [*损失函数与小批量梯度下降*],
      [线性回归均方误差与感知机 \ 对数似然与多分类交叉熵等价 \ 正规方程 $O(d^3)$ 矩阵求逆瓶颈 \ 小批量随机梯度与矩阵向量化]),
    (2 * (bw + gap), [三、保障未知泛化], [*偏差方差权衡与正则化约束*],
      [多项式特征、欠拟合与过拟合 \ 偏差方差分解与三集交叉验证 \ $L_2$ 岭回归、$L_1$ 稀疏与早停法 \ 异或线性不可分与特征组合局限]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.24), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.82), (x + bw, 3.98),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([参数\ 寻优], [泛化\ 控制])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.90), (x_to - 0.04, 2.90), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.38), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.82), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.50), anchor: "east", tiny[突破单层超平面局限])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.1.2 至 6.1.6 深度神经网络与自适应优化体系*\
      #small[通过多层非线性复合函数自动学习层次化特征表示，结合反向传播自动微分与现代优化器训练深度模型]],
    new: false, w: 0.85pt)
})
