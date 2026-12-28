// 4.3.4 Raft 持久化与快照压缩以及网络分区下 ReadIndex 与 LeaseRead 线性一致强读图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.15

  // 左栏 持久化三元组与检查点快照截断 (0 .. 6.72)
  rect((0, 0.10), (6.72, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.36, 6.08), anchor: "center", [*持久化状态与日志快照前缀截断*])

  unit(draw, (0.22, 4.44), (6.50, 5.76),
    tiny[*回复前必先落盘（`fsync`）的持久三元组*\
      `currentTerm` 与 `votedFor` 防重启后一任两投\
      `log[]` 防重启丢失已向多数派承诺的日志条目\
      `commitIndex` 与 `lastApplied` 驻内存重建],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.22, 2.54), (3.42, 4.18),
    tiny[*状态机检查点快照*\
      `lastIncludedIdx = 800`\
      `lastIncludedTerm = 6`\
      键值表与客户端去重表],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (3.68, 2.54), (6.50, 4.18),
    tiny[*保留尾部活跃日志*\
      `idx 801 (T6)`\
      `idx 802..805 (T7)`\
      前缀 `1..800` 截断回收],
    bg: accent.lighten(90%), c: accent)

  line((3.42, 3.36), (3.68, 3.36), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0.22, 0.30), (6.50, 2.28),
    tiny[*极落后慢副本 `InstallSnapshot` 追赶*\
      当慢副本 `nextIndex <= 800` 时前缀日志已回收\
      主节点发送快照块，慢副本原子替换状态机与去重表\
      裁除 `<= 800` 冲突旧日志并推进 `lastApplied`],
    bg: white, c: ink)

  // 右栏 网络分区旧主陈旧读与 ReadIndex / LeaseRead (6.96 .. 14.15)
  rect((6.96, 0.10), (W, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.55, 6.08), anchor: "center", [*孤立旧主陈旧读与高速线性一致强读*])

  unit(draw, (7.18, 4.30), (13.93, 5.76),
    tiny[*分区下直读本地主节点内存违背线性一致性*\
      网络分区孤立旧主 `S1 (T2, x=1)`，其尚未察觉失位\
      多数派 `{S2, S3}` 选新主 `S2 (T3)` 在 $t_1$ 提交 `x=2`\
      $t_2 > t_1$ 直读旧主 `S1` 内存返回旧值 `x=1` 酿成脏读],
    bg: warn.lighten(91%), c: warn)

  unit(draw, (7.18, 2.14), (13.93, 4.06),
    tiny[*方案一 `ReadIndex` 轻量心跳确认（零写盘）*\
      1. 确认本任期已提交过条目（如当选首条 `no-op`）\
      2. 记录 `read_idx = commitIndex` 发一轮空心跳\
      3. 获多数派确认在位，等 `lastApplied >= read_idx` 读],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (7.18, 0.30), (13.93, 1.90),
    tiny[*方案二 `LeaseRead` 本地时钟租约读（零网络）*\
      多数派心跳后在最小选举超时扣漂移裕度内直读本地内存\
      吞吐最高但依赖有界时钟漂移，时钟跳变或暂停会致脏读],
    bg: purple.lighten(92%), c: purple)
})
