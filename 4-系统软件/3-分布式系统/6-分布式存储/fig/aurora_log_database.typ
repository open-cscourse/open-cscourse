// 4.3.6 传统主从数据库多重写放大对比 AWS Aurora 日志即数据库存算分离架构。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏
  rect((0.0, 0.0), (6.40, 5.30), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.20, 5.00), [*传统云上主从单体库五重写放大*])

  unit(draw, (0.30, 3.65), (3.00, 4.60),
    [#small[*主库实例*]\ #tiny[SQL 层加存储引擎]\ #tiny[后台检查点刷脏页]],
    bg: white)

  unit(draw, (3.40, 3.65), (6.10, 4.60),
    [#small[*备库实例*]\ #tiny[收 Binlog 重做 SQL]\ #tiny[重复写一套完整磁盘]],
    bg: white)

  unit(draw, (0.30, 1.70), (6.10, 2.95),
    [#small[*五股跨网络与块设备写入流量叠加*]\ #tiny[`Redo` 日志、`16 KiB` 脏数据页、防撕裂双写缓冲]\ #tiny[`Binlog` 主备同步以及底层云块存储多副本镜像]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.30, 0.25), (6.10, 1.15),
    [#tiny[*网络 I/O 严重放大，检查点抖动且备库切换慢*]],
    bg: white, c: warn, w: 0.6pt)

  line((3.00, 4.12), (3.40, 4.12), stroke: 0.85pt + warn, mark: arrow(warn))
  line((1.65, 3.65), (2.10, 2.95), stroke: 1.0pt + warn, mark: arrow(warn))
  line((4.75, 3.65), (4.30, 2.95), stroke: 1.0pt + warn, mark: arrow(warn))

  // 右栏
  rect((6.70, 0.0), (13.90, 5.30), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.30, 5.00), [*AWS Aurora 日志即数据库存算分离架构*])

  unit(draw, (6.95, 3.65), (10.15, 4.60),
    [#small[*无状态读写主计算节点*]\ #tiny[仅保留 SQL 与内存缓冲池]\ #tiny[*跨网只发轻量 Redo 日志*]],
    new: true)

  unit(draw, (10.45, 3.65), (13.65, 4.60),
    [#small[*多台共享存储只读副本*]\ #tiny[收主节点日志刷新热缓存]\ #tiny[免独立建库达毫秒级延迟]],
    bg: okc.lighten(90%), c: okc)

  line((10.15, 4.12), (10.45, 4.12), stroke: (paint: okc, thickness: 0.9pt, dash: "dashed"), mark: arrow(okc))

  // 三个可用区六副本共享存储层
  unit(draw, (6.95, 1.55), (9.05, 2.75),
    [#small[*可用区 1*]\ #tiny[存储节点 S1, S2]\ #tiny[日志落盘后台物化]],
    new: true)

  unit(draw, (9.25, 1.55), (11.35, 2.75),
    [#small[*可用区 2*]\ #tiny[存储节点 S3, S4]\ #tiny[对等反熵补齐缺口]],
    new: true)

  unit(draw, (11.55, 1.55), (13.65, 2.75),
    [#small[*可用区 3*]\ #tiny[存储节点 S5, S6]\ #tiny[按 LSN 吐出数据页]],
    new: true)

  line((8.30, 3.65), (8.00, 2.75), stroke: 1.05pt + accent, mark: arrow(accent))
  line((8.70, 3.65), (10.30, 2.75), stroke: 1.05pt + accent, mark: arrow(accent))
  line((9.10, 3.65), (12.40, 2.75), stroke: 1.05pt + accent, mark: arrow(accent))
  line((12.60, 2.75), (12.20, 3.65), stroke: 0.85pt + okc, mark: arrow(okc))
  content((10.30, 3.22), [#tiny[仅下推 Redo（4/6 即提交）/ 缺页按 LSN 读取]])

  unit(draw, (6.95, 0.25), (13.65, 1.15),
    [#tiny[*省去整页跨网刷盘与检查点风暴*；`4/6` 写多数派]\ #tiny[容忍整可用区故障，`3/6` 读多数派守住已提交数据]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
