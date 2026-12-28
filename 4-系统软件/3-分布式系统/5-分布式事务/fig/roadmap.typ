// 4.3.5 分布式事务开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.62
  let W = 4 * bw + 3 * gap  // 14.18 cm

  unit(draw, (0, 5.10), (W, 6.08),
    align(center)[*跨分片多对象并发读写与节点崩溃下分布式事务的核心追问*\
      #small[如何在数据分片散落各地且缺乏理想全局时钟时，兼顾多对象原子隔离契约、实时先后顺序与高吞吐]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、事务与并发控制], [*可串行化与快照隔离*],
      [跨键不变量与冲突图 \ 严格两阶段锁防死锁 \ 多版本快照与写偏斜]),
    (1 * (bw + gap), [二、两阶段提交协议], [*全票表决与预写日志*],
      [多数派对比全票表决 \ 预备刷盘与不确定态 \ 阻塞缺陷与共识分层]),
    (2 * (bw + gap), [三、Spanner 外部一致], [*有界误差与提交等待*],
      [跨洲实时序与无锁读 \ 原子钟误差区间接口 \ 提交等待封锁不确定]),
    (3 * (bw + gap), [四、现代事务新范式], [*去中心与确定性演进*],
      [主锁原子提交与授时 \ 确定性定序免除协调 \ 远程内存与补偿事务]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.22), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.96),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([跨片\ 提交], [广域\ 定序], [范式\ 演进])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.36), anchor: "center", align(center, text(size: 6.6pt, fill: accent)[#labels.at(i)]))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑云原生分片数据库与微服务])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接单对象一致性与共识状态机，构筑分片键值存储与云原生数据库核心基石*\
      #small[依托第 4.3.2 至 4.3.4 节线性一致与 Raft 共识组，支撑第 4.3.6 节分片存储与第 8.3.1 节数据库引擎]],
    new: false, w: 0.85pt)
})
