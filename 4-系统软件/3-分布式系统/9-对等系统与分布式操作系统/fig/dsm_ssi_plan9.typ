// 4.3.9 图 5 软件 DSM 伪共享对比孪生差异合并以及分布式操作系统向命名空间容器的演进。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 0.0 .. 6.85, 高 6.50
  rect((0.0, 0.0), (6.85, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.42, 6.20), [#small[*A. 页级 DSM 伪共享对比 LRC 孪生差异*]])

  unit(draw, (0.22, 4.62), (6.63, 5.88),
    [#tiny[*顺序一致单写者页协议（IVY）的 4 KiB 伪共享*]\ #tiny[节点 0 写偏移 `0..3` 与节点 1 写同页偏移 `8..11`]\ #tiny[触发整页跨网乒乓迁移与对端页表反复失效]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.22, 2.74), (3.28, 4.36),
    [#tiny[*节点 0 并发写同页*]\ #tiny[首写建干净孪生页 `Twin`]\ #tiny[本地连写偏移 `0..3`]\ #tiny[`release` 产出 `Diff0`]],
    new: true)

  unit(draw, (3.57, 2.74), (6.63, 4.36),
    [#tiny[*节点 1 并发写同页*]\ #tiny[各自建 `Twin` 互不阻塞]\ #tiny[本地连写偏移 `8..11`]\ #tiny[`release` 产出 `Diff1`]],
    new: true)

  line((1.75, 2.74), (3.10, 1.96), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.10, 2.74), (3.75, 1.96), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (0.22, 0.22), (6.63, 1.94),
    [#tiny[*惰性释放一致性（TreadMarks LRC）与解聚内存*]\ #tiny[仅在下一持锁者 `acquire` 时传轻量写通告]\ #tiny[缺页时按向量因果序合并 `Diff0` 与 `Diff1`]\ #tiny[当代演进为 RDMA 单边原语直访机架解聚内存池]],
    bg: okc.lighten(90%), c: okc)

  // 右栏 7.15 .. 14.00, 高 6.50
  rect((7.15, 0.0), (14.00, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.57, 6.20), [#small[*B. 单一系统映像、Plan 9 与容器演进*]])

  unit(draw, (7.38, 4.62), (10.42, 5.88),
    [#tiny[*网络操作系统 NOS*]\ #tiny[各机自治独立内核视图]\ #tiny[显式远程登录与文件拷贝]],
    bg: white)

  unit(draw, (10.68, 4.62), (13.77, 5.88),
    [#tiny[*内核级 SSI 与进程迁移*]\ #tiny[LOCUS、Amoeba、Sprite]\ #tiny[受制局部故障与残余依赖]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (7.38, 2.52), (13.77, 4.36),
    [#tiny[*贝尔实验室 Plan 9 的两项极简正交原语*]\ #tiny[其一，统一 `9P` 协议将远端 `/proc`、`/net` 抽象为文件树]\ #tiny[其二，进程私有命名空间经 `rfork(RFNAMEG)` 写时克隆]\ #tiny[借 `bind / mount` 按需嫁接远端资源，免除内核臃肿]],
    new: true)

  line((10.57, 2.52), (10.57, 1.96), stroke: 1.0pt + okc, mark: arrow(okc))

  unit(draw, (7.38, 0.22), (13.77, 1.94),
    [#tiny[*现代云原生演化归宿*]\ #tiny[放弃跨机强耦合单体内核，保持单机独立 Linux 内核]\ #tiny[*容器命名空间（4.1.13）*直接继承 Plan 9 视图隔离]\ #tiny[*Kubernetes 集群编排（4.3.8）*在用户态实现弹性调度]],
    bg: okc.lighten(90%), c: okc)
})
