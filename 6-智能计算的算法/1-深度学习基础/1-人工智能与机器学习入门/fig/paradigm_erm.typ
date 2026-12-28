// 6.1.1 传统符号规则编程与机器学习经验风险最小化闭环对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧外框 0 .. 6.35
  rect((0, 0.10), (6.35, 5.75), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((3.175, 5.42), anchor: "center", [*传统符号规则编程范式*])

  unit(draw, (0.30, 3.95), (2.90, 4.95),
    align(center)[*输入数据 $x$*\ #tiny[结构化字段或传感信号]], w: 0.8pt)
  unit(draw, (3.45, 3.95), (6.05, 4.95),
    align(center)[*人工编写规则*\ #tiny[显式条件分支与阈值]], w: 0.8pt)

  line((1.60, 3.95), (2.70, 3.25), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.75, 3.95), (3.65, 3.25), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (1.40, 2.25), (4.95, 3.25),
    align(center)[*确定性程序执行*\ #tiny[CPU 主机逐条求值逻辑规则]], bg: white, w: 0.8pt)
  line((3.175, 2.25), (3.175, 1.70), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (1.60, 0.95), (4.75, 1.70),
    align(center)[*输出结果 $y$*], bg: white, w: 0.8pt)

  content((3.175, 0.48), anchor: "center",
    tiny(text(fill: warn)[高维图像与自然语言难以人工穷举边界条件]))

  // 右侧外框 6.75 .. 14.15 (总宽 14.15 cm)
  rect((6.75, 0.10), (14.15, 5.75), radius: 0.12, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((10.45, 5.42), anchor: "center", text(fill: accent)[*机器学习经验风险最小化与泛化推理*])

  unit(draw, (7.05, 4.00), (10.15, 5.00),
    align(center)[*训练集 $(x^((i)), y^((i)))$*\ #tiny[$N$ 个独立同分布观测样本]], new: true)
  unit(draw, (10.50, 4.00), (13.85, 5.00),
    align(center)[*参数化假设 $f_theta (x)$*\ #tiny[权重参数 $theta in Theta$ 待求解]], new: true)

  line((8.60, 4.00), (8.60, 3.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.18, 4.00), (12.18, 3.35), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.05, 2.35), (10.35, 3.35),
    align(center)[*经验风险 $hat(R)(theta)$*\ #tiny[$frac(1, N) sum ell(f_theta (x^((i))), y^((i)))$]],
    bg: white, c: accent)
  unit(draw, (10.80, 2.35), (13.85, 3.35),
    align(center)[*梯度迭代寻优*\ #tiny[$theta <- theta - eta nabla hat(R)(theta)$]],
    bg: warn.lighten(93%), c: warn)

  line((10.35, 2.85), (10.80, 2.85), stroke: 0.8pt + warn, mark: arrow(warn))
  line((13.85, 2.85), (14.02, 2.85), (14.02, 4.50), (13.85, 4.50),
    stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))

  line((12.18, 2.35), (12.18, 1.65), stroke: 0.8pt + okc, mark: arrow(okc))
  content((12.30, 2.00), anchor: "west", tiny(text(fill: okc)[收敛得 $hat(theta)$]))

  unit(draw, (7.05, 0.45), (9.95, 1.65),
    align(center)[*未知测试样本 $x_"new"$*\ #tiny[独立采样于真实分布 $P$]], bg: white)
  line((9.95, 1.05), (10.55, 1.05), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (10.55, 0.45), (13.85, 1.65),
    align(center)[*学习所得模型 $f_(hat(theta))$*\ #tiny[输出泛化预测 $hat(y)_"new"$]],
    bg: okc.lighten(91%), c: okc)
})
