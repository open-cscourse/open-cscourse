// 6.1.1 传统显式规则编程对比统计机器学习经验风险最小化数据流。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：传统显式规则编程 (0 .. 7.8)
  rect((0, 0), (7.8, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((3.9, 6.45), anchor: "center", [*传统显式规则编程*])

  unit(draw, (0.45, 4.55), (3.70, 5.85),
    align(center)[*观测输入 $x$*\ #tiny[像素或传感信号]])
  unit(draw, (4.10, 4.55), (7.35, 5.85),
    align(center)[*人工手写规则*\ #tiny[确定性条件分支]])

  line((2.08, 4.55), (3.30, 3.80), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.72, 4.55), (4.50, 3.80), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (1.35, 2.55), (6.45, 3.80),
    align(center)[*规则引擎逐条求值*\ #tiny[固定分支逻辑，无参数寻优]], bg: white)
  line((3.9, 2.55), (3.9, 1.90), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (1.75, 0.90), (6.05, 1.90),
    align(center)[*输出判定结果 $y$*], bg: white)
  content((3.9, 0.42), anchor: "center",
    tiny(text(fill: bad)[自然图像与语言变体难以人工穷举]))

  // 右面板：统计机器学习经验风险最小化 (8.4 .. 17.6)
  rect((8.4, 0), (17.6, 6.9), radius: 0.14, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((13.0, 6.45), anchor: "center", text(fill: accent)[*统计机器学习与经验风险最小化*])

  unit(draw, (8.80, 4.55), (12.75, 5.85),
    align(center)[*独立同分布训练集*\ #tiny[$N$ 对 $(x^((i)), y^((i)))$ 样本]], new: true)
  unit(draw, (13.20, 4.55), (17.15, 5.85),
    align(center)[*参数化假设 $f_theta (x)$*\ #tiny[可调权重 $theta in Theta$]], new: true)

  line((10.78, 4.55), (10.78, 3.80), stroke: 0.8pt + accent, mark: arrow(accent))
  line((15.18, 4.55), (15.18, 3.80), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.80, 2.55), (12.75, 3.80),
    align(center)[*经验风险 $hat(R)(theta)$*\ #tiny[$frac(1, N) sum ell(f_theta (x^((i))), y^((i)))$]],
    bg: white, c: accent)
  unit(draw, (13.20, 2.55), (17.15, 3.80),
    align(center)[*梯度迭代寻优*\ #tiny[$theta <- theta - eta nabla hat(R)(theta)$]],
    bg: bad.lighten(93%), c: bad)

  line((12.75, 3.18), (13.20, 3.18), stroke: 0.8pt + bad, mark: arrow(bad))
  line((17.15, 3.18), (17.38, 3.18), (17.38, 5.20), (17.15, 5.20),
    stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))

  line((15.18, 2.55), (15.18, 1.85), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (8.80, 0.50), (12.45, 1.85),
    align(center)[*未知测试输入 $x_"new"$*\ #tiny[独立采样于分布 $P$]], bg: white)
  line((12.45, 1.18), (13.20, 1.18), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (13.20, 0.50), (17.15, 1.85),
    align(center)[*收敛模型 $f_(hat(theta))$*\ #tiny[输出泛化预测 $hat(y)_"new"$]],
    bg: okc.lighten(91%), c: okc)
})
