#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 3.75), (4.9, 5.2),
    [客户端接入\ #tiny[GeoDNS 就近解析]\ #tiny[Anycast 任播入口]],
    bg: soft)

  boxnode(draw, (6.0, 3.75), (11.5, 5.2),
    [四层包转发 L4 LB\ #tiny[ECMP 散列至 Maglev]\ #tiny[五元组哈希保连接]],
    new: true)

  boxnode(draw, (12.6, 3.75), (17.6, 5.2),
    [七层应用网关 L7 GW\ #tiny[TLS 卸载与路由鉴权]\ #tiny[协议转换与统一限流]],
    new: true)

  line((4.9, 4.48), (6.0, 4.48), stroke: 0.9pt + ink, mark: arrow(ink))
  line((11.5, 4.48), (12.6, 4.48), stroke: 0.9pt + accent, mark: arrow(accent))

  rect((0.0, 1.55), (17.6, 3.22), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((8.8, 2.96), [#small[无状态应用实例池（会话外置，秒级水平扩缩容）]])

  boxnode(draw, (0.6, 1.72), (5.5, 2.7),
    [实例 1\ #tiny[等价可替]],
    new: true)
  boxnode(draw, (6.35, 1.72), (11.25, 2.7),
    [实例 2\ #tiny[扇出聚合]],
    new: true)
  boxnode(draw, (12.1, 1.72), (17.0, 2.7),
    [实例 N\ #tiny[弹性增减]],
    new: true)

  line((15.1, 3.75), (3.05, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))
  line((15.1, 3.75), (8.8, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))
  line((15.1, 3.75), (14.55, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (0.6, 0.0), (8.2, 1.12),
    [分布式内存缓存集群\ #tiny[Memcached / Redis 拦截高频读]],
    bg: okc.lighten(90%), c: okc)

  boxnode(draw, (9.4, 0.0), (17.0, 1.12),
    [分片持久化数据库底座\ #tiny[主从读写分离与水平分片存储]],
    bg: amb.lighten(90%), c: amb)

  line((4.4, 1.55), (4.4, 1.12), stroke: 0.85pt + okc, mark: arrow(okc))
  line((13.2, 1.55), (13.2, 1.12), stroke: 0.85pt + amb, mark: arrow(amb))
  line((8.2, 0.56), (9.4, 0.56), stroke: (paint: amb, thickness: 0.8pt, dash: "dashed"), mark: arrow(amb))
})
