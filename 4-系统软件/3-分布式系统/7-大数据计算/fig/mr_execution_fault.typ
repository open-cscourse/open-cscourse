// 4.3.7 MapReduce 集群两阶段执行流、本地预归约与容错机制图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部 Master 协调器 (宽 10.6 cm，单行 <= 38 汉字)
  unit(draw, (1.7, 5.75), (12.3, 6.48),
    [#small[*Master 协调器*（跟踪任务状态、登记本地中间文件地址、触发崩溃重跑与备份任务）]],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  // 左列 GFS 输入分片 (宽 2.20 cm，内框宽 1.88 cm <= 6 汉字)
  rect((0.0, 2.00), (2.20, 5.45), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(35%))
  content((1.10, 5.18), [#small[*GFS 输入块*]])
  unit(draw, (0.16, 4.12), (2.04, 4.88), [#tiny[*Split 0*\ 就近同机读]], bg: white)
  unit(draw, (0.16, 3.12), (2.04, 3.88), [#tiny[*Split 1*\ 就近同机读]], bg: white)
  unit(draw, (0.16, 2.12), (2.04, 2.88), [#tiny[*Split 2*\ 慢节点分片]], bg: white)

  // Map 阶段工作节点 (宽 3.45 cm，内框宽 3.13 cm <= 11 汉字)
  rect((2.55, 2.00), (6.00, 5.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.7pt + accent)
  content((4.275, 5.18), [#small[*Map 节点（预归约落盘）*]])

  unit(draw, (2.71, 4.12), (5.84, 4.88),
    [#tiny[`Map` 加 `Combiner`\ 写 $R$ 个*本地磁盘*桶]], bg: white, c: accent)

  unit(draw, (2.71, 3.12), (5.84, 3.88),
    [#tiny[*节点崩溃*本地盘失联\ 已完 Map 也须重跑]], bg: warn.lighten(92%), c: warn)

  unit(draw, (2.71, 2.12), (5.84, 2.88),
    [#tiny[*落伍慢任务*进度滞后\ 启动*备份任务*竞速]], bg: amber.lighten(90%), c: amber)

  // 输入到 Map 箭头
  line((2.04, 4.50), (2.71, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))
  line((2.04, 3.50), (2.71, 3.50), stroke: 0.85pt + warn, mark: arrow(warn))
  line((2.04, 2.50), (2.71, 2.50), stroke: 0.85pt + amber, mark: arrow(amber))

  // 中间全对全拉取混洗区 (x: 6.00 .. 8.35，宽 2.35 cm 足够放下说明文字)
  content((7.175, 5.20), [#tiny[*全对全拉取混洗*]])
  content((7.175, 4.88), [#tiny[`hash(k) mod R`]])
  line((5.84, 4.55), (8.51, 4.25), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.84, 4.40), (8.51, 2.85), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.84, 3.50), (8.51, 4.05), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))
  line((5.84, 2.58), (8.51, 3.90), stroke: 0.8pt + amber, mark: arrow(amber))
  line((5.84, 2.42), (8.51, 2.70), stroke: 0.8pt + amber, mark: arrow(amber))

  // Reduce 阶段工作节点 (x: 8.35 .. 11.45，内框宽 2.78 cm <= 10 汉字，高 1.15 cm 容纳 3 行)
  rect((8.35, 2.00), (11.45, 5.45), radius: 0.12, fill: okc.lighten(94%), stroke: 0.7pt + okc)
  content((9.90, 5.18), [#small[*Reduce 节点（归并）*]])

  unit(draw, (8.51, 3.72), (11.29, 4.86),
    [#tiny[*Reduce 0*\ 多路外部归并排序\ 按键执行归约聚合]], bg: white, c: okc)

  unit(draw, (8.51, 2.22), (11.29, 3.36),
    [#tiny[*Reduce 1*\ 写私有临时文件\ *原子重命名*提交]], bg: white, c: okc)

  // 右列 GFS 全局三副本输出 (x: 11.80 .. 14.00，内框宽 1.88 cm <= 6 汉字，高 1.14 cm)
  rect((11.80, 2.00), (14.00, 5.45), radius: 0.12, fill: soft, stroke: 0.7pt + okc)
  content((12.90, 5.18), [#small[*GFS 三副本*]])
  unit(draw, (11.96, 3.72), (13.84, 4.86),
    [#tiny[`part-00000`\ 全局持久存储\ 已完无需重算]], bg: okc.lighten(90%), c: okc)
  unit(draw, (11.96, 2.22), (13.84, 3.36),
    [#tiny[`part-00001`\ 全局持久存储\ 已完无需重算]], bg: okc.lighten(90%), c: okc)

  line((11.29, 4.29), (11.96, 4.29), stroke: 0.85pt + okc, mark: arrow(okc))
  line((11.29, 2.79), (11.96, 2.79), stroke: 0.85pt + okc, mark: arrow(okc))

  // Master 控制虚线
  line((4.275, 5.75), (4.275, 5.45), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
  line((9.90, 5.75), (9.90, 5.45), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))

  // 底部两张机制总结卡片 (宽 6.80 cm，每行严格 <= 24 汉字，高 1.55 cm 容纳 3 行)
  unit(draw, (0.0, 0.08), (6.80, 1.66),
    [#small[*确定性重执行容错的不对称边界*]\ #tiny[Map 中间结果仅写本机盘，宕机后已完任务也须重算]\ #tiny[Reduce 输出已入三副本 GFS，已完任务宕机免于重算]],
    bg: warn.lighten(95%), c: warn, w: 0.7pt)

  unit(draw, (7.20, 0.08), (14.00, 1.66),
    [#small[*推测执行防慢节点与幂等提交*]\ #tiny[尾声阶段为滞后慢任务启动备份任务，先完者胜出]\ #tiny[私有临时文件写出配合原子重命名，保障重试幂等]],
    bg: amber.lighten(94%), c: amber, w: 0.7pt)
})
