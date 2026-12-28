// 4.3.8 仓库级计算机（WSC）、云服务分层与轻量微虚拟机演进图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 WSC 成本能效与 IaaS/PaaS/SaaS
  rect((0.0, 0.0), (6.75, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.375, 5.36), [*仓库级计算机（WSC）与云服务抽象*])

  unit(draw, (0.25, 3.16), (6.50, 5.04),
    [*WSC 资源池化解耦与电能使用效率*\ #tiny[万台服务器经 Clos 脊叶网池化计算、内存与远端存储]\ #small[$"PUE" = P_"机房总功率" / P_"IT 设备功率"$（先进水平约 `1.10`）]\ #tiny[多租户混部提升利用率是摊薄硬件折旧与电费的核心]],
    new: true)

  unit(draw, (0.25, 2.22), (6.50, 2.88),
    [#small[*SaaS 软件即服务*] #tiny[（在线业务软件，租户零运维）]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (0.25, 1.25), (6.50, 1.91),
    [#small[*PaaS 平台即服务*] #tiny[（托管关系库、分布式缓存与消息流）]],
    new: true)

  unit(draw, (0.25, 0.28), (6.50, 0.94),
    [#small[*IaaS 基础设施即服务*] #tiny[（弹性虚拟机、VPC 与云块盘）]],
    bg: white)

  line((3.375, 0.94), (3.375, 1.25), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.375, 1.91), (3.375, 2.22), stroke: 0.8pt + ink, mark: arrow(ink))

  // 右栏 多租户虚拟化与微虚拟机演进
  rect((7.05, 0.0), (13.90, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.475, 5.36), [*多租户强隔离虚拟化与微虚拟机演进*])

  unit(draw, (7.28, 1.70), (9.24, 5.04),
    [*传统 QEMU*\ #tiny[完整主板仿真]\ #tiny[庞大设备模型]\ #tiny[频繁用户退出]\ #tiny[开销数百 MiB]\ #tiny[启动耗时数秒]],
    bg: white)

  unit(draw, (9.49, 1.70), (11.45, 5.04),
    [*AWS Nitro*\ #tiny[专用 DPU 板卡]\ #tiny[硬件卸载网块]\ #tiny[独立安全芯片]\ #tiny[极薄监控器层]\ #tiny[逼近裸机性能]],
    new: true)

  unit(draw, (11.70, 1.70), (13.66, 5.04),
    [*Firecracker*\ #tiny[五万行 Rust]\ #tiny[剔除固件总线]\ #tiny[仅留 virtio 块网]\ #tiny[内存 `< 5 MiB`]\ #tiny[启动 `< 125 ms`]],
    bg: okc.lighten(90%), c: okc)

  line((9.24, 3.37), (9.49, 3.37), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.45, 3.37), (11.70, 3.37), stroke: 0.9pt + okc, mark: arrow(okc))

  unit(draw, (7.28, 0.28), (13.66, 1.42),
    [#small[*硬件辅助虚拟化隔离底座（KVM / VT-x / EPT）*]\ #tiny[独立客户机内核阻断共享内核攻击面，兼顾安全与高密度]],
    bg: amb.lighten(92%), c: amb)
})
