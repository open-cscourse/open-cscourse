// 4.3.6 Sun NFS 无状态文件共享对比 Petal + Frangipani 对称分布式文件系统。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框
  rect((0.0, 0.0), (6.65, 5.25), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.32, 4.95), [*Sun NFS 无状态服务与关闭—打开一致性*])

  unit(draw, (0.25, 3.45), (3.15, 4.55),
    [#small[*客户端 A 写回缓存*]\ #tiny[`write()` 暂存本地内存]\ #tiny[`close()` 同步刷回服务端]],
    bg: white)

  unit(draw, (3.50, 3.45), (6.40, 4.55),
    [#small[*客户端 B 属性缓存*]\ #tiny[`open()` 发 `GETATTR` 验戳]\ #tiny[未重开并发读见陈旧块]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.55, 1.55), (6.10, 2.75),
    [#small[*无状态 NFS 服务端（内存中无打开文件表）*]\ #tiny[幂等请求 `WRITE(fh, offset, data)` 携带显式偏移]\ #tiny[句柄 `fh=(卷号, inode, 代数)` 且落盘后才回确认]],
    new: true)

  unit(draw, (1.15, 0.25), (5.50, 1.00),
    [#small[*服务端本地磁盘文件系统（直接重启免恢复）*]],
    bg: grey, c: ink.lighten(25%))

  line((1.70, 3.45), (2.30, 2.75), stroke: 0.9pt + accent, mark: arrow(accent))
  content((1.12, 3.10), [#tiny[`close` 刷盘]])
  line((4.35, 2.75), (4.95, 3.45), stroke: 0.9pt + warn, mark: arrow(warn))
  content((5.52, 3.10), [#tiny[`open` 验 `mtime`]])
  line((3.32, 1.55), (3.32, 1.00), stroke: 0.9pt + ink, mark: arrow(ink))

  // 右栏外框
  rect((6.95, 0.0), (13.90, 5.25), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.42, 4.95), [*Petal 虚拟块池与 Frangipani 对称锁日志*])

  unit(draw, (7.20, 3.55), (9.20, 4.55),
    [#small[*节点 S1*]\ #tiny[本地块缓存]\ #tiny[私有日志段 L1]],
    new: true)

  unit(draw, (9.42, 3.55), (11.42, 4.55),
    [#small[*节点 S2*]\ #tiny[本地块缓存]\ #tiny[私有日志段 L2]],
    new: true)

  unit(draw, (11.64, 3.55), (13.64, 4.55),
    [#small[*接管节点 S3*]\ #tiny[S2 租约过期后]\ #tiny[重放 L2 恢复]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (7.35, 1.85), (13.50, 2.90),
    [#small[*分布式租约读写锁服务（缓存一致性中枢）*]\ #tiny[读锁允许多机共享缓存；写锁触发回调迫使旧主持锁刷盘失效]],
    bg: amb.lighten(92%), c: amb)

  unit(draw, (7.20, 0.25), (13.64, 1.25),
    [#small[*Petal 虚拟化分布式共享块存储池*]\ #tiny[统一稀疏虚拟块地址空间，底层跨多机磁盘条带化与多副本容错]],
    bg: white, c: accent)

  line((8.20, 3.55), (8.60, 2.90), stroke: 0.8pt + amb, mark: arrow(amb))
  line((10.42, 3.55), (10.42, 2.90), stroke: 0.8pt + amb, mark: arrow(amb))
  line((12.64, 3.55), (12.20, 2.90), stroke: 0.8pt + okc, mark: arrow(okc))
  line((8.20, 1.85), (8.20, 1.25), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.64, 1.85), (12.64, 1.25), stroke: 0.8pt + okc, mark: arrow(okc))
  content((10.42, 1.54), [#tiny[刷回脏块与预写日志 / 崩溃后按版本号幂等重放]])
})
