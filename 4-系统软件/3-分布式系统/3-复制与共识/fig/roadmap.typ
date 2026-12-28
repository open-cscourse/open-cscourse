// 4.3.3 复制与共识开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*异步分区与节点崩溃下多副本容错的核心矛盾与设计追问*\
      #small[如何在掩蔽单机硬件失效的同时杜绝双主脑裂并维持多副本对外强线性一致性]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、状态机与主备], [*确定重放与脑裂根源*],
      [确定性状态机公理 \ 状态转移对比操作日志 \ 无仲裁切换双主脑裂]),
    (1 * (bw + gap), [二、链式与布局], [*CRAQ 扩展与反亲和*],
      [头尾流水线链式复制 \ 干净与脏版本分摊强读 \ 跨机架可用区副本放置]),
    (2 * (bw + gap), [三、共识与 Paxos], [*多数派交集与两阶段*],
      [FLP 不可能性与安全优先 \ 鸽巢原理法定人数交集 \ 单决议两阶段与活锁]),
    (3 * (bw + gap), [四、VR 与共识存储], [*单轮复制与分片落地*],
      [视图号与单轮日志追加 \ 视图切换最长日志恢复 \ 控制面解耦与多共识组]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([吞吐\ 拓扑], [仲裁\ 基石], [工程\ 落地])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接 Raft 协调服务与分布式存储])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接远程调用与线性一致性契约，构筑高可用分布式协调与存储内核*\
      #small[承接第 4.3.1 节超时二义性与第 4.3.2 节线性一致性，奠基第 4.3.4 节 Raft、第 4.3.5 节事务与第 4.3.6 节存储]],
    new: false, w: 0.85pt)
})
