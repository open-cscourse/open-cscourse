// 4.3.8 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  unit(draw, (0.0, 3.30), (13.90, 3.98),
    [#small[*承接 4.1.13 虚拟化与容器、4.2.4 至 4.2.5 数据中心网络以及 4.3.1 至 4.3.7 分布式存储与计算*]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  unit(draw, (0.00, 1.08), (2.54, 2.92),
    [*一、横向扩展*\ #tiny[多层无状态网关]\ #tiny[扇出尾延迟放大]\ #tiny[p95 对冲请求]],
    bg: white)

  unit(draw, (2.84, 1.08), (5.38, 2.92),
    [*二、大规模缓存*\ #tiny[旁路与直写拓扑]\ #tiny[租约防惊群脏写]\ #tiny[有界一致性哈希]],
    new: true)

  unit(draw, (5.68, 1.08), (8.22, 2.92),
    [*三、仓库级计算*\ #tiny[WSC 成本与 PUE]\ #tiny[IaaS 至 SaaS 层]\ #tiny[Nitro 与微虚拟机]],
    new: true)

  unit(draw, (8.52, 1.08), (11.06, 2.92),
    [*四、容器编排*\ #tiny[Borg 至 K8s 演进]\ #tiny[声明式调谐循环]\ #tiny[QoS 在离线混部]],
    new: true)

  unit(draw, (11.36, 1.08), (13.90, 2.92),
    [*五、无服务器*\ #tiny[事件驱动缩至零]\ #tiny[快照恢复减冷启]\ #tiny[FaaS 与状态解耦]],
    bg: okc.lighten(90%), c: okc)

  line((2.54, 2.00), (2.84, 2.00), stroke: 1.0pt + accent, mark: arrow(accent))
  line((5.38, 2.00), (5.68, 2.00), stroke: 1.0pt + accent, mark: arrow(accent))
  line((8.22, 2.00), (8.52, 2.00), stroke: 1.0pt + accent, mark: arrow(accent))
  line((11.06, 2.00), (11.36, 2.00), stroke: 1.0pt + accent, mark: arrow(accent))

  line((6.95, 3.30), (6.95, 2.95), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((12.63, 1.08), (12.63, 0.75), stroke: 0.9pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.05), (13.90, 0.73),
    [#small[*支撑海量高并发在线服务、多租户弹性云计算底座以及第 8 章智能计算集群调度系统*]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
