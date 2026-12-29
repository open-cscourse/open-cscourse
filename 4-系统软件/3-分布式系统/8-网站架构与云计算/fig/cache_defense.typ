#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 2.25), (17.6, 5.15), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((8.8, 4.82), [旁路缓存读写竞态与 64 位租约令牌防护])

  boxnode(draw, (0.45, 2.5), (5.55, 4.45),
    [1. 读未命中\ #tiny[R1 领租约 1]\ #tiny[查库得旧值 v1]],
    new: true)

  boxnode(draw, (6.25, 2.5), (11.35, 4.45),
    [2. 写后失效\ #tiny[W1 改库为 v2]\ #tiny[删键并废租约 1]],
    bg: amb.lighten(90%), c: amb)

  boxnode(draw, (12.05, 2.5), (17.15, 4.45),
    [3. 拦截脏写\ #tiny[R1 持废牌回填]\ #tiny[失配被拒保新值]],
    bg: bad.lighten(90%), c: bad)

  line((5.55, 3.48), (6.25, 3.48), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.35, 3.48), (12.05, 3.48), stroke: 0.9pt + amb, mark: arrow(amb))

  boxnode(draw, (0.0, 0.0), (5.35, 1.8),
    [防穿透（空键攻击）\ #tiny[前置布隆过滤器位图]\ #tiny[回写短效空值哨兵]],
    bg: okc.lighten(90%), c: okc)

  boxnode(draw, (6.1, 0.0), (11.5, 1.8),
    [防击穿（热点惊群）\ #tiny[冷却窗口互斥单飞]\ #tiny[单请求查库余者等待]],
    new: true)

  boxnode(draw, (12.25, 0.0), (17.6, 1.8),
    [防雪崩（集中过载）\ #tiny[TTL 叠加随机抖动]\ #tiny[有界哈希顺延分流]],
    bg: amb.lighten(90%), c: amb)
})
