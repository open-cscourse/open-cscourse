// 4.3.7 Spark 窄依赖内存流水线融合、宽依赖混洗切分与谱系局部重算图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左区 Stage 0
  rect((0.0, 1.45), (8.0, 6.35), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.0, 5.95), [#small[阶段 0：窄依赖单机内存流水线融合]])

  unit(draw, (0.4, 4.55), (2.9, 5.45), [#tiny[父分区 A0]], bg: white)
  unit(draw, (0.4, 3.30), (2.9, 4.20), [#tiny[父分区 A1]], bg: white)
  unit(draw, (0.4, 2.05), (2.9, 2.95), [#tiny[父分区 A2]], bg: white)

  content((4.0, 5.30), [#tiny[`filter -> map`]])
  line((2.9, 5.00), (5.1, 5.00), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.9, 3.75), (5.1, 3.75), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.9, 2.50), (5.1, 2.50), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (5.1, 4.55), (7.6, 5.45), [#tiny[子分区 B0]], new: true)
  unit(draw, (5.1, 3.30), (7.6, 4.20), [#tiny[子分区 B1]], new: true)
  unit(draw, (5.1, 2.05), (7.6, 2.95), [#tiny[子分区 B2]], new: true)

  // 宽依赖阶段切分虚线与落盘混洗箭头
  line((9.1, 1.45), (9.1, 6.35), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((9.1, 6.72), [#tiny[宽依赖阶段边界（混洗桶落本地盘）]])

  line((7.6, 5.00), (10.7, 4.75), stroke: 0.75pt + bad, mark: arrow(bad))
  line((7.6, 4.85), (10.7, 2.90), stroke: 0.75pt + bad, mark: arrow(bad))
  line((7.6, 3.80), (10.7, 4.55), stroke: 0.75pt + bad, mark: arrow(bad))
  line((7.6, 3.65), (10.7, 2.75), stroke: 0.75pt + bad, mark: arrow(bad))
  line((7.6, 2.55), (10.7, 4.35), stroke: 0.75pt + bad, mark: arrow(bad))
  line((7.6, 2.40), (10.7, 2.55), stroke: 0.75pt + bad, mark: arrow(bad))

  // 右区 Stage 1
  rect((10.2, 1.45), (18.0, 6.35), radius: 0.14, fill: okc.lighten(94%), stroke: 0.8pt + okc)
  content((14.1, 5.95), [#small[阶段 1：宽依赖归约与谱系局部恢复]])

  unit(draw, (10.7, 3.95), (17.5, 5.45),
    [#tiny[分区 C0 -> D0（健康驻留内存）\ 故障期间零重算]], bg: white, c: okc)
  unit(draw, (10.7, 1.95), (17.5, 3.50),
    [#tiny[分区 C1 -> D1（执行器宕机丢失）\ 按谱系拉取落盘混洗桶仅重算 C1]], bg: bad.lighten(92%), c: bad)

  // 底部机制条
  unit(draw, (0.0, 0.0), (18.0, 1.10),
    [#tiny[常态仅记录粗粒度转换谱系而免除跨网多副本内存复制；长迭代链周期写可靠检查点截断旧祖先]],
    bg: soft, c: ink.lighten(30%))
})
