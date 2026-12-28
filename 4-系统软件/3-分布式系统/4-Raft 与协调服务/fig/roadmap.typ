// 4.3.4 Raft 与协调服务开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*从多决议共识原理走向生产级容错状态机与分布式控制面的核心追问*\
      #small[如何将共识分解为可验证的选举复制模块，并补齐持久化快照、平滑扩缩与防脑裂协调原语]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、选举与日志复制], [*选举限制与提交铁律*],
      [三态切换与任期逻辑钟 \ 候选日志新旧获票限制 \ 本任期多数派间接提交]),
    (1 * (bw + gap), [二、持久快照与强读], [*落盘截断与高速只读*],
      [三项核心状态先写落盘 \ 检查点快照与慢机追赶 \ ReadIndex 与租约强读]),
    (2 * (bw + gap), [三、成员变更与键值], [*平滑扩缩与幂等闭环*],
      [非原子切换双多数脑裂 \ 联合共识与单节点增删 \ 状态机内嵌去重键值库]),
    (3 * (bw + gap), [四、租约与协调服务], [*控制面原语与防护令*],
      [配置命名与临时租约键 \ 版本变更推送监听机制 \ GC 停顿幻觉与防护令牌]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([持久\ 运行], [服务\ 闭环], [集群\ 管控])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑分布式事务、分片存储与容器编排])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接幂等远程调用、线性一致性与状态机复制，铸就分布式控制面基石*\
      #small[承接第 4.3.1 节去重表、第 4.3.2 节线性一致与第 4.3.3 节多数派共识，服务第 4.3.5 至 4.3.8 节存储编排]],
    new: false, w: 0.85pt)
})
