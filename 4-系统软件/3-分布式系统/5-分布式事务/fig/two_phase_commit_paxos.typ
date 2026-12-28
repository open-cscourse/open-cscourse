// 4.3.5 两阶段提交 WAL 落盘与阻塞窗口图，以及共识分层架构（Raft/Paxos + 2PC）图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 2PC 时序、WAL 刷盘点与阻塞窗口 (0 .. 7.42, y: 0.10 .. 7.05)
  rect((0, 0.10), (7.42, 7.05), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.71, 6.72), anchor: "center", [*两阶段提交时序、WAL 落盘与阻塞窗口*])

  let xc = 1.18
  let xp1 = 3.76
  let xp2 = 6.12
  unit(draw, (0.35, 5.82), (2.01, 6.38), tiny[*协调者 C*], new: true)
  unit(draw, (2.88, 5.82), (4.64, 6.38), tiny[*参与者 P1*], bg: white, c: ink)
  unit(draw, (5.24, 5.82), (7.00, 6.38), tiny[*参与者 P2*], bg: white, c: ink)

  line((xc, 5.82), (xc, 1.32), stroke: 0.85pt + ink)
  line((xp1, 5.82), (xp1, 1.32), stroke: 0.85pt + ink)
  line((xp2, 5.82), (xp2, 1.32), stroke: 0.85pt + ink)

  // P1 的不确定等待态红色高亮条
  rect((xp1 - 0.13, 2.25), (xp1 + 0.13, 4.18), radius: 0.04, fill: warn.lighten(72%), stroke: 0.75pt + warn)
  content((xp1 + 1.12, 3.22), anchor: "center", tiny(text(fill: warn)[*不确定态*\ `In-Doubt`\ 持锁不可悔票]))

  // 阶段一 Prepare
  line((xc, 5.48), (xp1, 5.06), stroke: 0.8pt + accent, mark: arrow(accent))
  line((xc, 5.48), (xp2, 5.06), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.40, 5.48), anchor: "center", tiny(text(fill: accent)[`(1) Prepare`]))

  // 参与者 WAL fsync PREPARED
  unit(draw, (2.78, 4.35), (4.74, 4.92), tiny[*刷盘 `PREPARED`*], bg: warn.lighten(90%), c: warn)
  unit(draw, (5.14, 4.35), (7.10, 4.92), tiny[*刷盘 `PREPARED`*], bg: warn.lighten(90%), c: warn)

  // 回复 Vote Yes
  line((xp1, 4.18), (xc, 3.74), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((xp2, 4.18), (xc, 3.74), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((2.38, 4.14), anchor: "center", tiny(text(fill: okcol)[`(2) Vote Yes`]))

  // 协调者 WAL fsync COMMIT (全局原子生效点)
  unit(draw, (0.22, 2.95), (2.22, 3.62), tiny[*刷盘 `COMMIT`*\ 全局原子生效点], bg: okcol.lighten(88%), c: okcol)

  // 阶段二 Commit
  line((xc, 2.75), (xp1, 2.28), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((xc, 2.75), (xp2, 2.28), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((2.36, 2.68), anchor: "center", tiny(text(fill: okcol)[`(3) Commit`]))

  unit(draw, (2.82, 1.54), (4.70, 2.12), tiny[落盘并释放全锁], bg: white, c: okcol)
  unit(draw, (5.18, 1.54), (7.06, 2.12), tiny[落盘并释放全锁], bg: white, c: okcol)

  unit(draw, (0.22, 0.28), (7.20, 1.18),
    tiny[#text(fill: warn)[*单机 2PC 阻塞缺陷*] 若 `P1` 投 `Yes` 进入不确定态后\ 协调者 `C` 宕机且 `P2` 失联，`P1` 不敢提交或回滚而永久阻塞],
    bg: warn.lighten(92%), c: warn)

  // 右栏 共识对比 2PC，以及 Raft/Paxos + 2PC 分层高可用架构 (7.66 .. 14.18)
  rect((7.66, 0.10), (W, 7.05), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.92, 6.72), anchor: "center", [*多数派共识对比全票提交及分层架构*])

  unit(draw, (7.84, 4.72), (14.00, 6.38),
    tiny[*共识协议（Paxos/Raft）对比原子提交（2PC）分野*\
      *共识组* 各副本存同构全量状态，*多数派存活*即推进\
      *两阶段提交* 各分片管异构数据，*全票 `Yes`* 才提交\
      任一分片投 `No` 或失联，全局事务必须无条件回滚],
    bg: white, c: accent)

  // 分层架构框图
  rect((7.84, 0.28), (14.00, 4.50), radius: 0.10, fill: white, stroke: 0.75pt + purple)
  content((10.92, 4.22), anchor: "center", tiny(text(fill: purple)[*工业界 `Raft/Paxos + 2PC` 分层消除单机阻塞*]))

  unit(draw, (8.68, 2.98), (13.16, 3.90),
    tiny[*协调者 Raft/Paxos 共识组*\ `Leader C1` 与 `Follower C2, C3`],
    bg: purple.lighten(92%), c: purple)

  line((10.10, 2.98), (9.32, 2.34), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.74, 2.98), (12.52, 2.34), stroke: 0.9pt + accent, mark: arrow(accent))
  content((10.92, 2.66), anchor: "center", tiny(text(fill: accent)[跨组 `2PC`]))

  unit(draw, (8.02, 1.32), (10.76, 2.30),
    tiny[*账户 A 分片共识组*\ 多数派复制 `PREPARED`],
    new: true)

  unit(draw, (11.08, 1.32), (13.82, 2.30),
    tiny[*账户 B 分片共识组*\ 多数派复制 `PREPARED`],
    new: true)

  content((10.92, 0.76), anchor: "center",
    tiny[将单机 `WAL` 刷盘升级为共识组多数派日志复制\ 单机宕机毫秒级选新主续跑，彻底化解永久阻塞])
})
