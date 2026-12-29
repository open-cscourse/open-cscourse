// 9.2.3 图 5 读段堆叠贝叶斯变异检测与泛基因组变异图消除单一线性参考偏见。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧面板 读段堆叠与贝叶斯基因型判别 (0 .. 6.75)
  rect((0, 0.10), (6.75, 6.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.375, 6.26), anchor: "center", [*读段堆叠（Pileup）与变异检测演进*])

  unit(draw, (0.25, 4.46), (6.50, 5.88),
    align(center)[#small[*某基因组位点 `20x` 读段堆叠观测*]\
      #tiny[参考该位点为 `A`；覆盖读段含 `10` 条高质量 `A`（`Q30`，$epsilon = 0.001$）\
        同 `10` 条高质量 `C`（`Q30`，$epsilon = 0.001$）]],
    bg: white, c: ink)

  line((3.375, 4.46), (3.375, 4.06), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 2.12), (6.50, 4.06),
    align(center)[#small(text(fill: accent)[*贝叶斯二倍体似然模型与局部重组装*])\
      #tiny[综合先验 $Pr(G)$ 与逐碱基似然 $Pr(D | G)$ 求解后验\
        零星低质量 `Q10` 异色碱基归为噪声（判纯合 `AA`）\
        半数高质量 `Q30` 异色碱基高置信判为杂合变异 `AC`\
        `GATK` 在高变区构造局部德布鲁因图重拼单倍型]],
    new: true, w: 0.85pt)

  unit(draw, (0.25, 0.34), (6.50, 1.94),
    align(center)[#small(text(fill: purple)[*深度神经网络判别（如 DeepVariant）*])\
      #tiny[将邻域碱基、Phred 质量分、链方向与映射置信度编码为\ 多通道二维张量，由卷积网络分类纯合或杂合基因型]],
    bg: purple.lighten(93%), c: purple, w: 0.85pt)

  // 右侧面板 线性参考偏见对比泛基因组有向无环图 (7.05 .. 14.00)
  rect((7.05, 0.10), (14.00, 6.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.525, 6.26), anchor: "center", [*消除参考偏见的泛基因组变异图（DAG）*])

  unit(draw, (7.30, 4.38), (13.75, 5.88),
    align(center)[#small(text(fill: warn)[*单一线性参考（如 GRCh38）的参考偏见*])\
      #tiny[仅收录单一路径 `左翼 10bp -> A -> 右翼 10bp`\
        携带人群多态插入 `ATTGCCGA` 的读段因罚分过高被丢弃\
        导致非参考等位基因与结构变异系统性漏检]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  unit(draw, (7.35, 2.74), (9.15, 3.60), tiny[*左翼节点*\ `ACGT...`], bg: white, c: ink)
  unit(draw, (9.65, 3.38), (11.45, 4.08), tiny[参考分支 `A`], bg: white, c: ink)
  unit(draw, (9.65, 2.24), (11.45, 3.04), tiny(text(fill: safe)[*多态插入分支*\ `ATTGCCGA`]), bg: safe.lighten(90%), c: safe)
  unit(draw, (11.95, 2.74), (13.70, 3.60), tiny[*右翼节点*\ `ATCG...`], bg: white, c: ink)

  line((9.15, 3.30), (9.65, 3.72), stroke: 0.75pt + ink, mark: arrow(ink))
  line((9.15, 3.02), (9.65, 2.64), stroke: 0.85pt + safe, mark: arrow(safe))
  line((11.45, 3.72), (11.95, 3.30), stroke: 0.75pt + ink, mark: arrow(ink))
  line((11.45, 2.64), (11.95, 3.02), stroke: 0.85pt + safe, mark: arrow(safe))

  unit(draw, (7.30, 0.34), (13.75, 1.94),
    align(center)[#small(text(fill: safe)[*拓扑动态规划无偏比对与系统访存挑战*])\
      #tiny[沿有向无环图所有入边前驱递推，多态插入读段获满分匹配\
        节点分叉合流引入不规则指针追逐访存（呼应 8.3.1 稀疏图瓶颈）]],
    bg: safe.lighten(91%), c: safe, w: 0.85pt)
})
