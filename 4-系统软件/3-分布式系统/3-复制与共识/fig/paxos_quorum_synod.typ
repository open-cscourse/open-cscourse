// 4.3.3 多数派法定人数交集原理与单决议 Paxos 两阶段安全传承机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 FLP 部分同步准则与 2f+1 多数派交集见证 (0 .. 6.45, 内框宽 6.01cm -> 每行 <= 21 汉字)
  rect((0, 0.10), (6.45, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.22, 5.92), anchor: "center", [*FLP 边界与多数派法定人数交集*])

  unit(draw, (0.22, 4.46), (6.23, 5.56),
    tiny[*FLP 定理与工程铁律* 纯异步容单点崩溃无确定终止解\
      实用系统在任意恶劣分区*严守安全*，部分同步期保活性],
    bg: warn.lighten(92%), c: warn)

  // 5 副本交集示意图 (y: 2.00 .. 4.22)
  rect((0.28, 2.25), (4.08, 4.15), radius: 0.16, fill: accent.lighten(90%), stroke: 0.9pt + accent)
  rect((2.36, 2.05), (6.16, 3.95), radius: 0.16, fill: purple.lighten(90%), stroke: 0.9pt + purple)
  content((1.45, 3.90), anchor: "center", tiny(text(fill: accent)[*多数派 $Q_1$（批准 `"v1"`）*]))
  content((5.00, 2.28), anchor: "center", tiny(text(fill: purple)[*新轮次多数派 $Q_2$*]))

  unit(draw, (0.46, 2.68), (1.28, 3.42), tiny[`A0`], bg: white, c: accent)
  unit(draw, (1.42, 2.68), (2.24, 3.42), tiny[`A1`], bg: white, c: accent)
  unit(draw, (2.78, 2.62), (3.68, 3.48), tiny[*`A2`*\ 交集], bg: okcol.lighten(85%), c: okcol, w: 1.1pt)
  unit(draw, (4.18, 2.68), (5.00, 3.42), tiny[`A3`], bg: white, c: purple)
  unit(draw, (5.14, 2.68), (5.96, 3.42), tiny[`A4`], bg: white, c: purple)

  unit(draw, (0.22, 0.28), (6.23, 1.82),
    tiny[*鸽巢原理交集保证* $N = 2f + 1 = 5$ 时多数派 $Q = 3$\
      任意两多数派必满足 $|Q_1 inter Q_2| >= 3 + 3 - 5 = 1$\
      公共节点 `A2` 向新轮次提议者如实见证已接受提案],
    bg: okcol.lighten(90%), c: okcol)

  // 右栏 单决议 Paxos 两阶段协议与最高编号提案沿用规则 (6.72 .. 14.18, 内框宽 7.00cm -> 每行 <= 24 汉字)
  rect((6.72, 0.10), (W, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.45, 5.92), anchor: "center", [*单决议 Paxos 两阶段与 P2c 安全铁律*])

  unit(draw, (6.95, 4.46), (13.95, 5.56),
    tiny[*阶段一 Prepare(n) / Promise* 提议者选全局唯一递增号 $n$\
      接受者见 $n >$ `promised_n` 则刷新承诺（拒收 $< n$ 旧提案）\
      并回传此前已接受的最高提案 `(accepted_n, accepted_v)`],
    new: true)

  line((10.45, 4.46), (10.45, 4.08), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (6.95, 2.86), (13.95, 4.06),
    tiny[*提议者定值铁律（P2c 不变式）* 收齐 $>= f+1$ 份 `Promise` 后\
      若含已接受记录，*必须无条件沿用 `accepted_n` 最大的那个值*\
      唯当多数派均无已接受记录时，提议者才可提自身业务新值],
    bg: okcol.lighten(89%), c: okcol)

  line((10.45, 2.86), (10.45, 2.48), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (6.95, 1.44), (13.95, 2.46),
    tiny[*阶段二 Accept(n, v) / Accepted* 广播选定提案 `(n, v)`\
      接受者核验 $n >=$ `promised_n` 后落盘，满 $>= f+1$ 即批准],
    bg: white, c: ink)

  unit(draw, (6.95, 0.28), (13.95, 1.26),
    tiny(text(fill: warn)[*双提议者活锁* 两节点交替发更高 `Prepare` 互废对方 `Accept`\
      促使 Multi-Paxos 选稳定主节点复用阶段一承诺达成单轮提交]),
    bg: warn.lighten(92%), c: warn)
})
