// 4.3.7 分布式 SQL 优化器谓词下推、列裁剪与小表广播连接图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左半栏：朴素全网混洗连接
  rect((0.0, 0.0), (8.6, 6.45), radius: 0.14, fill: soft, stroke: 0.75pt + ink.lighten(30%))
  content((4.3, 6.02), [#small[朴素计划：全列扫描加双表混洗]])

  unit(draw, (0.4, 4.10), (4.1, 5.55), [#tiny[百吉字节事实表\ 全列反序列化]], bg: white)
  unit(draw, (4.5, 4.10), (8.2, 5.55), [#tiny[十兆字节维表\ 按键重分区]], bg: white)

  unit(draw, (0.4, 2.20), (8.2, 3.45),
    [#tiny[双表全网混洗与排序归并连接]], bg: bad.lighten(92%), c: bad)

  unit(draw, (0.4, 0.45), (8.2, 1.60),
    [#tiny[连接后才执行过滤与列裁剪]], bg: white)

  line((2.25, 4.10), (3.1, 3.45), stroke: 0.8pt + bad, mark: arrow(bad))
  line((6.35, 4.10), (5.5, 3.45), stroke: 0.8pt + bad, mark: arrow(bad))
  line((4.3, 2.20), (4.3, 1.60), stroke: 0.8pt + ink, mark: arrow(ink))

  // 右半栏：关系代数优化与广播连接
  rect((9.2, 0.0), (18.0, 6.45), radius: 0.14, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((13.6, 6.02), [#small[优化计划：谓词下推加广播连接]])

  unit(draw, (9.6, 4.10), (13.4, 5.55),
    [#tiny[列式存储仅读两列\ 谓词下推跳冷块]], new: true)
  unit(draw, (13.8, 4.10), (17.6, 5.55),
    [#tiny[小维表建哈希表\ 单次广播各节点]], bg: okc.lighten(88%), c: okc)

  unit(draw, (9.6, 2.20), (17.6, 3.45),
    [#tiny[本地广播哈希连接（事实表零混洗）]], bg: white, c: okc)

  unit(draw, (9.6, 0.45), (17.6, 1.60),
    [#tiny[紧凑列批配合 SIMD 向量化求值]], bg: white, c: accent)

  line((11.5, 4.10), (12.4, 3.45), stroke: 0.85pt + accent, mark: arrow(accent))
  line((15.7, 4.10), (14.8, 3.45), stroke: 0.85pt + okc, mark: arrow(okc))
  line((13.6, 2.20), (13.6, 1.60), stroke: 0.85pt + okc, mark: arrow(okc))
})
