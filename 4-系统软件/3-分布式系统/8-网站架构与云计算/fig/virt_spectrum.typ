#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.35), (17.6, 4.9), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((8.8, 4.62), [仓库级计算机（WSC，PUE 约 1.10）与云服务分层])

  boxnode(draw, (0.45, 3.55), (5.55, 4.35), [#small[IaaS 虚拟机与云盘]], bg: white)
  boxnode(draw, (6.25, 3.55), (11.35, 4.35), [#small[PaaS 托管库与缓存]], new: true)
  boxnode(draw, (12.05, 3.55), (17.15, 4.35), [#small[SaaS 在线业务应用]], bg: okc.lighten(90%), c: okc)

  line((5.55, 3.95), (6.25, 3.95), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.35, 3.95), (12.05, 3.95), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (0.0, 0.55), (4.05, 2.98),
    [传统虚拟机\ #tiny[KVM + QEMU]\ #tiny[全主板仿真]\ #tiny[数百 MiB]\ #tiny[启动数秒]],
    bg: white)

  boxnode(draw, (4.52, 0.55), (8.57, 2.98),
    [硬件卸载 VM\ #tiny[AWS Nitro]\ #tiny[DPU 卸载网块]\ #tiny[逼近裸机性能]\ #tiny[启动秒级]],
    new: true)

  boxnode(draw, (9.03, 0.55), (13.08, 2.98),
    [微虚拟机\ #tiny[Firecracker]\ #tiny[极简 virtio]\ #tiny[内存 `< 5 MiB`]\ #tiny[启动 `< 125 ms`]],
    bg: okc.lighten(90%), c: okc)

  boxnode(draw, (13.55, 0.55), (17.6, 2.98),
    [轻量容器\ #tiny[Container]\ #tiny[共享宿主内核]\ #tiny[调用面较宽]\ #tiny[启动 `2 ms`]],
    bg: amb.lighten(90%), c: amb)

  line((0.4, 0.16), (17.2, 0.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((8.8, -0.18), [#tiny[自左向右启动延迟递减、部署密度递增（微虚拟机兼顾硬隔离与敏捷弹性）]])
})
