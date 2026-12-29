// 4.3.7 MapReduce 本地分块映射、跨网按键混洗归并与不对称容错图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部主协调器
  unit(draw, (3.2, 6.20), (14.8, 7.25),
    [#small[主协调器 Master（位置感知派发、追踪地址与备份竞速）]],
    bg: accent.lighten(90%), c: accent)

  // 左列本地输入块
  unit(draw, (0.0, 4.30), (3.1, 5.75), [#tiny[数据块 0\ 同机读取]], bg: soft)
  unit(draw, (0.0, 2.35), (3.1, 3.80), [#tiny[数据块 1\ 故障分片]], bg: soft)
  unit(draw, (0.0, 0.40), (3.1, 1.85), [#tiny[数据块 2\ 慢节点分片]], bg: soft)

  // 映射与本地预归约列
  unit(draw, (3.7, 4.30), (8.4, 5.75),
    [#tiny[映射加本地预归约\ 写 R 个本地盘分区桶]], bg: white, c: accent)
  unit(draw, (3.7, 2.35), (8.4, 3.80),
    [#tiny[节点崩溃本地盘失联\ 已完映射也须重跑]], bg: bad.lighten(92%), c: bad)
  unit(draw, (3.7, 0.40), (8.4, 1.85),
    [#tiny[慢任务触发推测执行\ 启动备份任务竞速]], bg: amber.lighten(90%), c: amber)

  line((3.1, 5.02), (3.7, 5.02), stroke: 0.85pt + ink, mark: arrow(ink))
  line((3.1, 3.07), (3.7, 3.07), stroke: 0.85pt + bad, mark: arrow(bad))
  line((3.1, 1.12), (3.7, 1.12), stroke: 0.85pt + amber, mark: arrow(amber))

  // 跨网全对全混洗区
  content((9.65, 5.65), [#tiny[按键哈希混洗]])
  line((8.4, 5.10), (10.9, 4.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.4, 4.90), (10.9, 1.85), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.4, 3.07), (10.9, 4.35), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
  line((8.4, 1.25), (10.9, 4.15), stroke: 0.8pt + amber, mark: arrow(amber))
  line((8.4, 1.00), (10.9, 1.65), stroke: 0.8pt + amber, mark: arrow(amber))

  // 归约节点列
  unit(draw, (10.9, 3.55), (14.6, 5.35),
    [#tiny[归约节点 0\ 多路归并聚合]], bg: white, c: okc)
  unit(draw, (10.9, 0.85), (14.6, 2.65),
    [#tiny[归约节点 1\ 临时文件重命名]], bg: white, c: okc)

  // 右列三副本全局输出
  unit(draw, (15.2, 3.55), (18.2, 5.35),
    [#tiny[三副本输出 0\ 已完免重算]], bg: okc.lighten(90%), c: okc)
  unit(draw, (15.2, 0.85), (18.2, 2.65),
    [#tiny[三副本输出 1\ 幂等提交]], bg: okc.lighten(90%), c: okc)

  line((14.6, 4.45), (15.2, 4.45), stroke: 0.85pt + okc, mark: arrow(okc))
  line((14.6, 1.75), (15.2, 1.75), stroke: 0.85pt + okc, mark: arrow(okc))
  line((6.05, 6.20), (6.05, 5.75), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
  line((12.75, 6.20), (12.75, 5.35), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
})
