#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 3.85), (5.3, 5.15),
    [API Server 与 etcd\ #tiny[Raft 共识存储期望状态]],
    new: true)

  boxnode(draw, (6.2, 3.85), (11.7, 5.15),
    [控制器与调度器\ #tiny[水平触发持续比对实际差值]],
    new: true)

  boxnode(draw, (12.6, 3.85), (17.6, 5.15),
    [服务网格控制面\ #tiny[下发熔断灰度与证书策略]],
    bg: okc.lighten(90%), c: okc)

  line((5.3, 4.5), (6.2, 4.5), stroke: 0.9pt + accent, mark: arrow(accent))

  rect((0.0, 0.0), (17.6, 3.3), radius: 0.14, fill: soft, stroke: 0.75pt + grey)
  content((8.8, 3.02), [#small[工作节点 Kubelet（CNI 扁平网络 + CSI 存储卷 + 64 GiB 在离线 QoS 混部）]])

  rect((0.45, 1.12), (10.55, 2.7), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((5.5, 2.44), [#tiny[在线 Guaranteed / Burstable Pod（共享网络栈）]])
  boxnode(draw, (0.75, 1.28), (5.15, 2.2), [#small[业务主容器]\ #tiny[配额保底]], new: true)
  boxnode(draw, (5.85, 1.28), (10.25, 2.2), [#small[Envoy 边车]\ #tiny[mTLS 与遥测]], bg: okc.lighten(90%), c: okc)
  line((5.15, 1.74), (5.85, 1.74), stroke: 0.8pt + okc, mark: arrow(okc))

  boxnode(draw, (11.05, 1.12), (17.15, 2.7),
    [离线 BestEffort Pod\ #tiny[零配额借用闲置内存]\ #tiny[超压时最先被驱逐]],
    bg: amb.lighten(90%), c: amb)

  rect((0.45, 0.25), (6.95, 0.88), fill: accent.lighten(84%), stroke: 0.7pt + accent)
  content((3.7, 0.56), [#tiny[在线实占 26 GiB（配额 48 GiB）]])
  rect((6.95, 0.25), (12.95, 0.88), fill: amb.lighten(85%), stroke: 0.7pt + amb)
  content((9.95, 0.56), [#tiny[离线借用 24 GiB]])
  rect((12.95, 0.25), (17.15, 0.88), fill: grey, stroke: 0.6pt + ink)
  content((15.05, 0.56), [#tiny[余量 14 GiB]])

  line((8.95, 3.85), (8.95, 3.3), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.65, 3.3), (2.65, 3.85), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))
  line((15.1, 3.85), (8.6, 2.7), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))
})
