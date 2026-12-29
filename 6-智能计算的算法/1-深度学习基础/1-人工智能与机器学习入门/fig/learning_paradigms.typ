// 6.1.1 监督学习、自监督预测、无监督结构发现与强化学习环境交互四范式。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左上：监督学习 (0 .. 8.5, 4.0 .. 7.6)
  rect((0, 4.0), (8.5, 7.6), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.25, 7.20), anchor: "center", text(fill: accent)[*监督学习（成对真实标签引导）*])

  unit(draw, (0.45, 5.70), (3.85, 6.75), align(center)[*输入特征 $x$*], bg: white, c: accent)
  unit(draw, (4.65, 5.70), (8.05, 6.75), align(center)[*预测 $hat(y) = f_theta (x)$*], new: true)
  line((3.85, 6.22), (4.65, 6.22), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.45, 4.30), (3.85, 5.35), align(center)[*人工标注 $y$*], bg: white)
  unit(draw, (4.65, 4.30), (8.05, 5.35), align(center)[*监督损失 $ell(hat(y), y)$*], bg: bad.lighten(93%), c: bad)
  line((3.85, 4.82), (4.65, 4.82), stroke: 0.8pt + bad, mark: arrow(bad))
  line((6.35, 5.70), (6.35, 5.35), stroke: 0.8pt + bad, mark: arrow(bad))

  // 右上：自监督学习 (9.1 .. 17.6, 4.0 .. 7.6)
  rect((9.1, 4.0), (17.6, 7.6), radius: 0.14, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((13.35, 7.20), anchor: "center", text(fill: okc)[*自监督学习（内生掩码预测）*])

  unit(draw, (9.55, 5.70), (12.95, 6.75), align(center)[*无标注序列 $x$*], bg: white)
  unit(draw, (13.75, 5.70), (17.15, 6.75), align(center)[*上下文掩码 $tilde(x)$*], bg: okc.lighten(90%), c: okc)
  line((12.95, 6.22), (13.75, 6.22), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (9.55, 4.30), (12.95, 5.35), align(center)[*被遮盖原片段*], bg: white, c: okc)
  unit(draw, (13.75, 4.30), (17.15, 5.35), align(center)[*还原预测损失*], bg: bad.lighten(93%), c: bad)
  line((11.25, 5.70), (11.25, 5.35), stroke: 0.8pt + okc, mark: arrow(okc))
  line((15.45, 5.70), (15.45, 5.35), stroke: 0.8pt + bad, mark: arrow(bad))
  line((12.95, 4.82), (13.75, 4.82), stroke: 0.8pt + bad, mark: arrow(bad))

  // 左下：无监督学习 (0 .. 8.5, 0 .. 3.6)
  rect((0, 0), (8.5, 3.6), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((4.25, 3.20), anchor: "center", [*无监督学习（内蕴结构发现）*])

  unit(draw, (0.45, 1.70), (3.85, 2.75), align(center)[*无标签集 ${x}$*], bg: white)
  unit(draw, (4.65, 1.70), (8.05, 2.75), align(center)[*分布与距离度量*], bg: white)
  line((3.85, 2.22), (4.65, 2.22), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.45, 0.30), (3.85, 1.35), align(center)[*簇结构聚类*], bg: white)
  unit(draw, (4.65, 0.30), (8.05, 1.35), align(center)[*低维流形降维*], bg: white)
  line((5.65, 1.70), (2.85, 1.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.35, 1.70), (6.35, 1.35), stroke: 0.8pt + ink, mark: arrow(ink))

  // 右下：强化学习 (9.1 .. 17.6, 0 .. 3.6)
  rect((9.1, 0), (17.6, 3.6), radius: 0.14, fill: accent.lighten(96%), stroke: 0.8pt + ink.lighten(20%))
  content((13.35, 3.20), anchor: "center", [*强化学习（环境交互与延迟回报）*])

  unit(draw, (9.55, 1.70), (12.95, 2.75), align(center)[*智能体策略 $pi_theta$*], new: true)
  unit(draw, (13.75, 1.70), (17.15, 2.75), align(center)[*动态交互环境*], bg: white)
  line((12.95, 2.22), (13.75, 2.22), stroke: 0.8pt + accent, mark: arrow(accent))
  content((13.35, 2.52), anchor: "center", tiny[$a_t$])

  unit(draw, (9.55, 0.30), (12.95, 1.35), align(center)[*最大化累积回报*], bg: okc.lighten(91%), c: okc)
  unit(draw, (13.75, 0.30), (17.15, 1.35), align(center)[*状态 $s_(t+1)$ 与奖励 $r_t$*], bg: white)
  line((15.45, 1.70), (15.45, 1.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((13.75, 0.82), (12.95, 0.82), stroke: 0.8pt + okc, mark: arrow(okc))
  line((11.25, 1.35), (11.25, 1.70), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))
})
