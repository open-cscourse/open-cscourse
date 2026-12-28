// 4.3.5 Google Spanner TrueTime 误差区间、Commit Wait 外部一致性证明与无锁快照只读图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 TrueTime API 与 Commit Wait 几何证明 (0 .. 7.36, y: 0.10 .. 7.05)
  rect((0, 0.10), (7.36, 7.05), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.68, 6.72), anchor: "center", [*TrueTime 误差区间与提交等待证明*])

  // 子框一 TrueTime 硬件与区间定义
  unit(draw, (0.18, 4.90), (7.18, 6.38),
    tiny[*TrueTime API（GPS 接收机与铷原子钟双源正交冗余）*\
      显式返回误差区间 `TT.now() = [earliest, latest]`\
      半宽 $epsilon in [1, 7]" ms"$，确保真实时刻 $t_"abs"$ 必在区间内],
    bg: white, c: accent)

  // 子框二 T1 -> T2 Commit Wait 严格保证 s1 < s2
  rect((0.18, 0.28), (7.18, 4.68), radius: 0.10, fill: white, stroke: 0.75pt + okcol)
  content((3.68, 4.40), anchor: "center", tiny(text(fill: okcol)[*$T_1$ 提交返回后 $T_2$ 启动，提交等待必保 $s_1 < s_2$*]))

  // 真实物理时间轴 t_abs
  line((0.52, 1.56), (6.88, 1.56), stroke: 0.85pt + ink, mark: arrow(ink))
  content((6.45, 1.28), anchor: "center", tiny[$t_"abs"$ 真实轴])

  // T1 选戳时刻 ta (x=1.45), TT=[0.95, 1.95], s1=2.02
  line((0.95, 3.70), (1.95, 3.70), stroke: 2.0pt + accent)
  circle((1.45, 3.70), radius: 0.06, fill: ink, stroke: none)
  circle((2.02, 3.70), radius: 0.08, fill: warn, stroke: none)
  content((1.88, 4.00), anchor: "center", tiny(text(fill: warn)[$T_1$ 选 $s_1 >= "latest"$]))
  line((2.02, 3.70), (2.02, 1.56), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((2.02, 1.28), anchor: "center", tiny(text(fill: warn)[$s_1$]))

  // Commit Wait 区间 (x: 1.36 -> 3.38)
  rect((1.36, 2.76), (3.38, 3.28), radius: 0.06, fill: warn.lighten(88%), stroke: 0.8pt + warn)
  content((2.37, 3.02), anchor: "center", tiny(text(fill: warn)[*Commit Wait* ($2 epsilon$)]))

  // T1 结束等待时刻 tb (x=3.30), TT=[2.80, 3.80], earliest=2.80 > s1=2.02
  line((2.80, 2.25), (3.80, 2.25), stroke: 2.0pt + okcol)
  circle((3.30, 2.25), radius: 0.07, fill: okcol, stroke: none)
  line((3.30, 2.76), (3.30, 1.56), stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"))
  content((3.35, 1.28), anchor: "center", tiny(text(fill: okcol)[$t_"commit"$]))
  content((5.35, 2.25), anchor: "center", tiny(text(fill: okcol)[等 `earliest` $> s_1$ 放锁]))

  // T2 在 x=4.95 启动并选戳 s2 >= latest
  line((4.45, 3.45), (5.45, 3.45), stroke: 2.0pt + purple)
  circle((4.95, 3.45), radius: 0.06, fill: ink, stroke: none)
  circle((5.52, 3.45), radius: 0.08, fill: purple, stroke: none)
  line((5.52, 3.45), (5.52, 1.56), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"))
  content((5.52, 1.28), anchor: "center", tiny(text(fill: purple)[$s_2$]))
  content((5.15, 3.82), anchor: "center", tiny(text(fill: purple)[$T_2$ 选 $s_2 >= "latest"$]))

  content((3.68, 0.72), anchor: "center",
    tiny[*严格不等式链*\ $s_1 < t_"earliest"(t_b) <= t_"commit"(T_1) < t_"start"(T_2) <= s_2$])

  // 右栏 读写事务重叠优化与跨洲无锁快照只读事务 (7.60 .. 14.18)
  rect((7.60, 0.10), (W, 7.05), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.89, 6.72), anchor: "center", [*复制重叠与跨洲无锁一致性只读*])

  unit(draw, (7.78, 4.38), (14.00, 6.38),
    tiny[*(1) 读写事务（`SS2PL + 2PC + Paxos` 重叠掩蔽）*\
      协调者取 $s >= max("TT.latest", max s_"prep")$\
      将 `2ε` 提交等待与跨机房 `Paxos` 日志复制并行重叠\
      当 $epsilon approx 1 ~ 3" ms"$ 时几乎不额外拉长广域延迟],
    new: true)

  unit(draw, (7.78, 1.84), (14.00, 4.16),
    tiny[*(2) 跨洲无锁只读事务（零加锁且不阻塞写）*\
      取 $s_"read" = "TT.now().latest"$ 就近读本地从副本\
      待副本安全水位 $t_"safe" = min(t_"safe"^"Paxos", t_"safe"^"TM") >= s_"read"$\
      （日志已追平且无更早预备戳的 `In-Doubt` 事务）\
      直接按 `MVCC` 读 $s_"read"$ 快照并兑现外部一致性],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (7.78, 0.28), (14.00, 1.62),
    tiny[*软硬协同工程启示*\
      升级机房原子钟与校时网络压窄不确定度半径 $epsilon$\
      可直接缩短持锁等待窗口并提升全球分布式事务吞吐],
    bg: purple.lighten(92%), c: purple)
})
