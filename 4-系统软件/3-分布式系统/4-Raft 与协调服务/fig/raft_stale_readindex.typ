#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.15), (17.6, 8.05), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 7.62), anchor: "center", text(weight: "bold", fill: ink)[隔离分区旧主直读引发陈旧脏数据])

  boxnode(draw, (0.5, 4.65), (7.6, 7.10),
    small[少数派分区：孤立旧主 `S1` (T2)\ 未知失位，内存仍存 `route = v1`\ 本地直读将返回过期脏数据],
    bg: bad.lighten(91%), c: bad)

  line((8.5, 4.55), (8.5, 7.20), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
  content((8.5, 4.32), anchor: "center", tiny(text(fill: bad)[分区隔离]))

  boxnode(draw, (9.4, 4.65), (17.1, 7.10),
    small[多数派分区：`{S2, S3}` 新主 `S2` (T3)\ 提交 `noop` 后已更新 `route = v2`\ 集群最新已提交值为 `v2`],
    bg: okcol.lighten(90%), c: okcol)

  rect((0, 0), (17.6, 3.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 3.38), anchor: "center", text(weight: "bold", fill: ink)[零写盘线性一致只读协议])

  boxnode(draw, (0.5, 0.45), (3.8, 2.85),
    small[1. 锚定水位\ 记录此刻\ `read_idx`],
    bg: accent.lighten(90%), c: accent)

  line((3.8, 1.65), (4.35, 1.65), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (4.35, 0.45), (8.25, 2.85),
    small[2. `ReadIndex` 心跳\ 获多数派确认\ 此刻仍在位],
    bg: accent.lighten(90%), c: accent)

  line((8.25, 1.65), (8.80, 1.65), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (8.80, 0.45), (12.2, 2.85),
    small[3. 追平读内存\ `last_applied >=`\ `read_idx`],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (12.7, 0.45), (17.1, 2.85),
    small[`LeaseRead` 租约读\ 租约窗内省去网络往返\ 依赖有界时钟漂移],
    bg: purple.lighten(92%), c: purple)
})
