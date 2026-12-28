// 4.3.8 网站多层无状态横向扩展架构与扇出尾延迟对冲请求示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框
  rect((0.0, 0.0), (6.75, 5.75), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.375, 5.44), [*多层无状态横向扩展网站架构*])

  unit(draw, (0.25, 4.28), (6.50, 5.12),
    [*边缘接入与四层负载均衡*\ #tiny[GeoDNS 就近解析 + Anycast ECMP / Maglev 分发]],
    bg: white)

  unit(draw, (0.25, 3.16), (6.50, 4.00),
    [*七层反向代理与 API 网关*\ #tiny[TLS 终端卸载、路由鉴权、令牌桶限流与熔断]],
    new: true)

  unit(draw, (0.25, 1.88), (2.18, 2.84),
    [*无状态服务 A*\ #tiny[会话外置扩容]],
    new: true)
  unit(draw, (2.41, 1.88), (4.34, 2.84),
    [*无状态服务 B*\ #tiny[并行扇出聚合]],
    new: true)
  unit(draw, (4.57, 1.88), (6.50, 2.84),
    [*无状态服务 C*\ #tiny[实例随时替换]],
    new: true)

  unit(draw, (0.25, 0.26), (3.25, 1.52),
    [*分布式内存缓存层*\ #tiny[Memcached / Redis]\ #tiny[拦截九成以上读流量]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (3.50, 0.26), (6.50, 1.52),
    [*分片持久化存储层*\ #tiny[只读副本与分片数据库]\ #tiny[承载强一致事务状态]],
    bg: amb.lighten(90%), c: amb)

  line((3.375, 4.28), (3.375, 4.00), stroke: 0.9pt + ink, mark: arrow(ink))
  line((1.21, 3.16), (1.21, 2.84), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.375, 3.16), (3.375, 2.84), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.53, 3.16), (5.53, 2.84), stroke: 0.8pt + accent, mark: arrow(accent))

  line((1.75, 1.88), (1.75, 1.52), stroke: 0.8pt + okc, mark: arrow(okc))
  line((5.00, 1.88), (5.00, 1.52), stroke: 0.8pt + amb, mark: arrow(amb))
  line((3.25, 0.89), (3.50, 0.89), stroke: (paint: amb, thickness: 0.8pt, dash: "dashed"), mark: arrow(amb))

  // 右栏外框
  rect((7.05, 0.0), (13.90, 5.75), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.475, 5.44), [*扇出尾延迟放大与 p95 对冲请求*])

  unit(draw, (7.30, 3.52), (13.65, 5.12),
    [*并行扇出尾延迟放大定律*\ #tiny[单节点超 p99 阈值概率 $p = 0.01$，并行扇出 $m$ 个子服务]\ #small[$P("最慢子请求超阈值") = 1 - (1 - p)^m$]\ #tiny[$m = 50$ 时达 $39.5%$，$m = 100$ 时升至 $63.4%$]],
    bg: warn.lighten(92%), c: warn)

  // 对冲请求时间轴框
  rect((7.30, 0.26), (13.65, 3.26), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((10.475, 2.98), [#small[*对冲请求（Hedged Requests）抑制长尾时序*]])

  // 时间刻度轴
  line((7.65, 0.68), (13.35, 0.68), stroke: 0.7pt + ink, mark: arrow(ink))
  content((7.80, 0.46), [#tiny[`0 ms`]])
  content((9.40, 0.46), [#tiny[`15 ms (p95)`]])
  content((10.85, 0.46), [#tiny[`25 ms`]])
  content((12.90, 0.46), [#tiny[`160 ms`]])

  // 主请求慢节点条
  rect((7.75, 2.14), (13.05, 2.64), radius: 0.06, fill: warn.lighten(86%), stroke: 0.7pt + warn)
  content((10.40, 2.39), [#tiny[副本 1 遇垃圾回收停顿（原路耗时 `160 ms`，提前取消）]])

  // p95 触发虚线
  line((9.40, 2.72), (9.40, 0.68), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))

  // 对冲次请求快节点条
  rect((9.40, 1.38), (10.95, 1.88), radius: 0.06, fill: okc.lighten(85%), stroke: 0.8pt + okc)
  content((10.175, 1.63), [#tiny[副本 2 快响应]])

  content((10.475, 1.02), [#tiny[仅增 `5.1%` 调用，扇出 `p99` 由 `178.9 ms` 降至 `51.6 ms`]])
})
