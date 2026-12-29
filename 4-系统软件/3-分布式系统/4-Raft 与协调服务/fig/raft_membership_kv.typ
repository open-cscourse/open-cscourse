#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.8, 7.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((4.4, 7.35), anchor: "center", text(weight: "bold", fill: ink)[成员变更防脑裂])

  boxnode(draw, (0.4, 5.10), (8.4, 6.85),
    small[3 节点直切 5 节点反例\ `{S1, S2}` 与 `{S3, S4, S5}` 不相交\ 同任期分裂双主],
    bg: bad.lighten(91%), c: bad)

  boxnode(draw, (0.4, 2.80), (8.4, 4.70),
    small[联合共识两阶段过渡\ 过渡态须获新旧双多数派同意\ 提交后切至新配置],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.4, 0.45), (8.4, 2.40),
    small[单节点增删\ 每次仅变 1 台投票机\ 新旧多数派必相交],
    bg: okcol.lighten(90%), c: okcol)

  rect((9.2, 0), (17.6, 7.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((13.4, 7.35), anchor: "center", text(weight: "bold", fill: ink)[内嵌去重键值闭环])

  boxnode(draw, (9.6, 5.35), (17.2, 6.85),
    small[客户端携 `(client_id, seq)`\ 旧主宕机后向新主重传],
    bg: white, c: ink)

  line((13.4, 5.35), (13.4, 4.75), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (9.6, 3.15), (17.2, 4.73),
    small[Raft 复制指令日志\ 提交后驱动状态机],
    bg: accent.lighten(90%), c: accent)

  line((13.4, 3.15), (13.4, 2.55), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (9.6, 0.45), (17.2, 2.53),
    small[状态机与快照内嵌 `dedup_table`\ 命中 `seq <= last_seq` 回传缓存\ 阻止重复执行 `append`],
    bg: purple.lighten(92%), c: purple)
})
