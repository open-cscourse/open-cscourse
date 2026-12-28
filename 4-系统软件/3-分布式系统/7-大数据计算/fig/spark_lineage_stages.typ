// 4.3.7 Spark 窄依赖与宽依赖划分、阶段流水线切分及谱系局部重算图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左区 Stage 0 (ShuffleMapStage)
  rect((0.0, 1.65), (5.55, 5.65), radius: 0.12, fill: accent.lighten(94%), stroke: 0.8pt + accent)
  content((2.775, 5.38), [#small[*Stage 0（窄依赖单机内存流水线融合）*]])

  // RDD A
  rect((0.18, 1.88), (2.05, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(25%))
  content((1.115, 4.76), [#tiny[*RDD A（HDFS）*]])
  unit(draw, (0.34, 3.92), (1.89, 4.46), [#tiny[分区 `A0`]], bg: soft)
  unit(draw, (0.34, 3.08), (1.89, 3.62), [#tiny[分区 `A1`]], bg: soft)
  unit(draw, (0.34, 2.24), (1.89, 2.78), [#tiny[分区 `A2`]], bg: soft)

  // RDD B (x: 3.48 .. 5.36，中间留出 1.43 cm 放窄依赖标签)
  rect((3.48, 1.88), (5.36, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + accent)
  content((4.42, 4.76), [#tiny[*RDD B（内存）*]])
  unit(draw, (3.64, 3.92), (5.20, 4.46), [#tiny[分区 `B0`]], new: true)
  unit(draw, (3.64, 3.08), (5.20, 3.62), [#tiny[分区 `B1`]], new: true)
  unit(draw, (3.64, 2.24), (5.20, 2.78), [#tiny[分区 `B2`]], new: true)

  // 窄依赖一对一箭头与无重叠标注
  content((2.76, 4.45), [#tiny[`map/filter`]])
  content((2.76, 2.04), [#tiny[*窄依赖*]])
  line((1.89, 4.19), (3.64, 4.19), stroke: 0.9pt + accent, mark: arrow(accent))
  line((1.89, 3.35), (3.64, 3.35), stroke: 0.9pt + accent, mark: arrow(accent))
  line((1.89, 2.51), (3.64, 2.51), stroke: 0.9pt + accent, mark: arrow(accent))

  // 宽依赖混洗切分边界
  line((6.00, 1.65), (6.00, 5.65), stroke: (paint: warn, thickness: 1.0pt, dash: "dashed"))
  content((6.00, 5.90), [#tiny[*宽依赖阶段切分与混洗落盘*]])

  // 宽依赖交叉箭头 (B0,B1,B2 -> C0,C1)
  line((5.20, 4.19), (6.72, 3.92), stroke: 0.75pt + warn, mark: arrow(warn))
  line((5.20, 4.08), (6.72, 2.80), stroke: 0.75pt + warn, mark: arrow(warn))
  line((5.20, 3.35), (6.72, 3.80), stroke: 0.75pt + warn, mark: arrow(warn))
  line((5.20, 3.25), (6.72, 2.68), stroke: 0.75pt + warn, mark: arrow(warn))
  line((5.20, 2.56), (6.72, 3.68), stroke: 0.75pt + warn, mark: arrow(warn))
  line((5.20, 2.45), (6.72, 2.56), stroke: 0.75pt + warn, mark: arrow(warn))

  // 中右区 Stage 1 (ResultStage)
  rect((6.45, 1.65), (9.72, 5.65), radius: 0.12, fill: okc.lighten(93%), stroke: 0.8pt + okc)
  content((8.085, 5.38), [#small[*Stage 1（归约后窄依赖）*]])

  rect((6.58, 1.88), (9.58, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + okc)
  content((8.08, 4.76), [#tiny[*RDD C `->` D（Action）*]])
  unit(draw, (6.72, 3.50), (9.44, 4.38),
    [#tiny[分区 `C0 -> D0`（存活）\ 正常驻留内存]], bg: okc.lighten(90%), c: okc)
  unit(draw, (6.72, 2.18), (9.44, 3.12),
    [#tiny[分区 `C1 -> D1`（*丢失*）\ 按谱系拉取混洗桶重算]], bg: warn.lighten(92%), c: warn)

  // 右侧两张机理卡片 (宽 4.00 cm，每行 <= 14 汉字，高 1.90 cm 容纳 4 行)
  unit(draw, (10.00, 3.75), (14.00, 5.65),
    [#small[*基于谱系的轻量局部恢复*]\ #tiny[常态省去跨网三副本内存复制]\ #tiny[窄依赖丢失仅重算单条父分区]\ #tiny[宽依赖读上游落盘混洗桶恢复]],
    new: true)

  unit(draw, (10.00, 1.65), (14.00, 3.50),
    [#small[*周期检查点截断超长谱系*]\ #tiny[百轮迭代使宽依赖链持续累积]\ #tiny[异步将关键 RDD 写入可靠存储]\ #tiny[切断旧祖先边以限制重算深度]],
    bg: soft, c: ink.lighten(25%))

  // 底部迭代 I/O 对比横幅 (宽 14.0 cm，拆为两行短句避免溢出)
  unit(draw, (0.0, 0.08), (14.00, 1.38),
    [#small[*多轮迭代对比*]\ #tiny[MapReduce 每轮强制序列化写入并重新读回三副本分布式磁盘文件系统，磁盘与网络 I/O 沉重]\ #tiny[Spark 将热 RDD 驻留集群内存跨轮复用，通过惰性转换算子记录逻辑谱系，由动作算子触发执行]],
    bg: okc.lighten(94%), c: okc, w: 0.7pt)
})
