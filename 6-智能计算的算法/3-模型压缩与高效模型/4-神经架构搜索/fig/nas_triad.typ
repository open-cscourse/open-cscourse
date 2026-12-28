// 6.3.4 神经架构搜索的三要素闭环与搜索空间谱系。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上半部：三要素闭环
  unit(draw, (0.0, 2.95), (4.20, 5.45),
    align(center)[#text(fill: accent)[*一、搜索空间*\ #tiny[Search Space $cal(A)$]] \ #v(3pt)
      #tiny[界定合法拓扑与候选算子集 \ 链式逐层宏观搜索空间 \ 重复单元微观搜索空间 \ 分阶段层次化混合空间]],
    new: true, w: 0.9pt)

  unit(draw, (5.00, 2.95), (9.20, 5.45),
    align(center)[#text(fill: accent)[*二、搜索策略*\ #tiny[Search Strategy]] \ #v(3pt)
      #tiny[平衡候选空间探索与利用 \ 随机基线与贝叶斯代理采集 \ 强化学习控制器策略梯度 \ 老化进化与可微梯度松弛]],
    new: true, w: 0.9pt)

  unit(draw, (10.00, 2.95), (14.20, 5.45),
    align(center)[#text(fill: ok_col)[*三、性能评估策略*\ #tiny[Performance Estimation]] \ #v(3pt)
      #tiny[低代价度量精度与硬件开销 \ 早停外推与网络态射继承 \ 权重共享超网与免训练代理 \ 硬件延迟查找表与预测器]],
    bg: ok_col.lighten(91%), c: ok_col, w: 0.9pt)

  // 正向箭头
  line((4.24, 4.20), (4.96, 4.20), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.60, 4.55), anchor: "center", tiny[界定域])

  line((9.24, 4.45), (9.96, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.60, 4.82), anchor: "center", tiny(text(fill: accent)[候选 $a$]))

  // 评估回传折线
  line((12.10, 2.95), (12.10, 2.38), (7.10, 2.38), (7.10, 2.91),
    stroke: 0.85pt + warn, mark: arrow(warn))
  content((9.60, 2.13), anchor: "center",
    tiny(text(fill: warn)[回传验证集准确率 $"Acc"(a)$、目标设备实测延迟 $"Lat"(a)$ 与峰值内存]))

  // 下半部：三类搜索空间对比条
  let sw = 4.34
  let sgap = 0.59
  let spaces = (
    (0.0, [*链式宏观空间*], [逐层独立选核宽与跳连 \ 紧贴硬件真实串行流水 \ 深度增加时组合数激增]),
    (sw + sgap, [*重复单元微观空间*], [仅搜常规与降采样两类块 \ 压缩自由度且易跨集迁移 \ 多分支碎片算子访存偏慢]),
    (2 * (sw + sgap), [*分阶段层次化空间*], [兼顾块内算子与阶段深宽 \ 允许浅层深层异构分工 \ 现代端侧高效网络主流]),
  )
  for (sx, stitle, sbody) in spaces {
    unit(draw, (sx, 0.10), (sx + sw, 1.72),
      align(center)[#small(stitle) \ #v(2pt) #tiny(sbody)],
      bg: grey.lighten(35%), c: ink.lighten(25%), w: 0.75pt)
  }
  line((2.10, 2.95), (2.10, 1.76), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
})
