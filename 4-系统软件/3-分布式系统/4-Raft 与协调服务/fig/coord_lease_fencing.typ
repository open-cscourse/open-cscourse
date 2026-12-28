// 4.3.4 协调服务控制面原语与分布式锁 GC 停顿幻觉及单调防护令牌机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.15

  // 左栏 协调服务控制面原语 (0 .. 6.12)
  rect((0, 0.10), (6.12, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.06, 6.08), anchor: "center", [*协调服务控制面定位与核心原语*])

  unit(draw, (0.22, 4.44), (5.90, 5.76),
    tiny[*控制面心脏（Chubby / ZooKeeper / etcd）*\
      专管小容量高关键元数据（配置、路由与选主）\
      全内存状态机配共识日志，拒存海量业务大对象],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (0.22, 2.42), (5.90, 4.18),
    tiny[*租约临时键（TTL Lease / Ephemeral）*\
      实例将注册键绑定会话租约，周期发心跳续期\
      断连超时后由主节点向 Raft 追加租约撤销日志\
      全体副本确定性删键，禁各机按本地钟私自删键],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.22, 0.30), (5.90, 2.16),
    tiny[*单调版本号（Revision）与监听（Watch）*\
      每次修改分配严格递增全局版本号 `revision`\
      客户端按版本流式订阅 `Watch(key, rev)`\
      免除高频轮询风暴，实时推送主控与节点变更],
    bg: white, c: ink)

  // 右栏 分布式锁 GC 停顿幻觉与单调防护令牌 (6.36 .. 14.15)
  rect((6.36, 0.10), (W, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.25, 6.08), anchor: "center", [*分布式锁 GC 停顿幻觉与单调防护令牌*])

  unit(draw, (6.58, 4.18), (13.93, 5.76),
    tiny[*仅靠租约锁无法阻止的客户端长 GC 停顿覆写事故*\
      1. `Client 1` 获锁后发写请求前突发 `15 s` 全局 `GC` 停顿\
      2. 协调服务在 `10 s` 过期释锁，`Client 2` 获新锁先写存储\
      3. `Client 1` 苏醒毫不知锁易主，迟到旧报文覆写新数据],
    bg: warn.lighten(91%), c: warn)

  unit(draw, (6.58, 2.54), (9.96, 3.90),
    tiny[*协调服务发锁颁令牌*\
      `Client 1` 获 `token = 33`\
      租约超时后重授新锁\
      `Client 2` 获 `token = 34`],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (10.38, 2.54), (13.93, 3.90),
    tiny[*下游存储服务端令牌守卫*\
      先收 `(34, V2)` 更新水位\
      记 `max_token = 34`\
      后收 `(33, V1)` 当即拦截],
    bg: okcol.lighten(90%), c: okcol)

  line((9.96, 3.22), (10.38, 3.22), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (6.58, 0.30), (13.93, 2.28),
    tiny[*端到端互斥安全闭环（发号与存储验号协同）*\
      协调服务以锁创建时的单调 `ModRevision` 充当防护令牌\
      下游存储记录资源 `max_token_seen`，小于该值一律拒绝\
      互斥安全彻底摆脱对客户端停顿与网络延迟上界的依赖],
    bg: purple.lighten(92%), c: purple)
})
