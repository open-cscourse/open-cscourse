// 4.3.8 容器编排声明式调谐混部与无服务器计算冷启动优化图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 Kubernetes 声明式调谐与 QoS 混部
  rect((0.0, 0.0), (6.80, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.40, 5.36), [*声明式调谐循环与 QoS 在离线混部*])

  unit(draw, (0.25, 4.02), (3.25, 5.04),
    [*API Server + etcd*\ #tiny[Raft 共识持久化期望 $S_"des"$]],
    new: true)

  unit(draw, (3.55, 4.02), (6.55, 5.04),
    [*控制器与调度器*\ #tiny[水平触发比对 $S_"des"$ 与 $S_"obs"$]],
    new: true)

  unit(draw, (0.25, 2.78), (6.55, 3.70),
    [#small[*工作节点 Kubelet 与 Pod（CNI 网络 / CSI 存储卷）*]\ #tiny[上报实际状态 $S_"obs"$ 并幂等执行创建、驱逐或滚动替换]],
    bg: white)

  line((3.25, 4.53), (3.55, 4.53), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.05, 4.02), (5.05, 3.70), stroke: 0.9pt + accent, mark: arrow(accent))
  line((1.75, 3.70), (1.75, 4.02), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))

  // QoS 混部单机内存条
  rect((0.25, 0.28), (6.55, 2.50), radius: 0.10, fill: white, stroke: 0.7pt + ink)
  content((3.40, 2.22), [#small[*单机 `64 GiB` 在离线超卖混部与分级驱逐*]])

  rect((0.45, 1.22), (2.75, 1.90), radius: 0.05, fill: accent.lighten(82%), stroke: 0.7pt + accent)
  content((1.60, 1.56), [#tiny[在线实占 `26 GiB`]])

  rect((2.75, 1.22), (5.05, 1.90), radius: 0.05, fill: okc.lighten(84%), stroke: 0.7pt + okc)
  content((3.90, 1.56), [#tiny[离线借用 `24 GiB`]])

  rect((5.05, 1.22), (6.35, 1.90), radius: 0.05, fill: grey, stroke: 0.6pt + ink.lighten(40%))
  content((5.70, 1.56), [#tiny[空闲 `14G`]])

  content((3.40, 0.72), [#tiny[按 `48 GiB` 配额保底在线，超压优先驱逐 `BestEffort`]])

  // 右栏 无服务器 FaaS 冷启动拆解与状态解耦
  rect((7.10, 0.0), (13.90, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.50, 5.36), [*无服务器计算（Serverless）冷启动与解耦*])

  rect((7.32, 2.78), (13.68, 5.04), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((10.50, 4.76), [#small[*冷启动耗时拆解与微虚拟机快照恢复加速*]])

  // 完整冷启动条
  rect((7.48, 4.02), (8.72, 4.44), fill: grey, stroke: 0.6pt + ink)
  content((8.10, 4.23), [#tiny[调度沙箱]])
  rect((8.72, 4.02), (10.12, 4.44), fill: warn.lighten(85%), stroke: 0.6pt + warn)
  content((9.42, 4.23), [#tiny[拉镜像层]])
  rect((10.12, 4.02), (12.38, 4.44), fill: amb.lighten(85%), stroke: 0.6pt + amb)
  content((11.25, 4.23), [#tiny[语言运行时导入]])
  content((13.04, 4.23), [#tiny[`350 ms`]])

  // 快照恢复条
  rect((7.48, 3.44), (9.68, 3.84), fill: accent.lighten(84%), stroke: 0.7pt + accent)
  content((8.58, 3.64), [#tiny[快照按需缺页恢复]])
  content((11.45, 3.64), [#tiny[`28 ms`（提速逾十倍）]])

  // 保活热复用条
  rect((7.48, 2.90), (8.36, 3.28), fill: okc.lighten(84%), stroke: 0.7pt + okc)
  content((7.92, 3.09), [#tiny[热池]])
  content((11.02, 3.09), [#tiny[`2 ms`（空闲超时自动缩容至零）]])

  unit(draw, (7.32, 1.52), (13.68, 2.50),
    [*事件触发无状态短命 FaaS 函数池*\ #tiny[毫秒级按量计费，实例无持久状态且禁止直接入站互连]],
    new: true)

  unit(draw, (7.32, 0.28), (13.68, 1.20),
    [*外部 BaaS 托管状态底座*\ #tiny[低延迟临时共享缓存 + 对象存储 S3 + 无服务器键值库]],
    bg: okc.lighten(90%), c: okc)

  line((10.50, 1.52), (10.50, 1.20), stroke: 0.9pt + okc, mark: arrow(okc))
})
