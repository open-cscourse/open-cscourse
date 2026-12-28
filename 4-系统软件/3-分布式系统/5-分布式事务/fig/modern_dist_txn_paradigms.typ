// 4.3.5 现代分布式事务演进四大范式对比图（Percolator、Calvin、FaRM RDMA、Saga）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 象限一 左上 Percolator 去中心化主锁两阶段提交 (0 .. 6.96, y: 3.74 .. 7.12)
  rect((0, 3.74), (6.96, 7.12), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + accent)
  content((3.48, 6.80), anchor: "center", [*Percolator 客户端驱动主锁原子提交*])

  unit(draw, (0.20, 4.96), (3.26, 6.46),
    tiny[*阶段一 Prewrite*\
      锁住全部待写键\
      选一行作 *主锁*\
      从锁记主锁指针],
    new: true)
  line((3.28, 5.71), (3.68, 5.71), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (3.70, 4.96), (6.76, 6.46),
    tiny[*阶段二 Commit*\
      单行原子翻转主锁\
      写 `Write@commit_ts`\
      全局即刻原子生效],
    bg: okcol.lighten(90%), c: okcol)

  content((3.48, 4.30), anchor: "center",
    tiny[客户端崩溃无妨，后续读者遇残留从锁回查主锁行状态\ 即可代为推进提交或清理回滚（启发 `TiDB / CockroachDB`）])

  // 象限二 右上 Calvin 确定性数据库先定序后执行 (7.22 .. 14.18, y: 3.74 .. 7.12)
  rect((7.22, 3.74), (W, 7.12), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + purple)
  content((10.70, 6.80), anchor: "center", [*Calvin 确定性数据库先定序后执行*])

  unit(draw, (7.42, 4.96), (10.48, 6.46),
    tiny[*(1) 前置共识定序*\
      执行前借 `Paxos`\
      敲定事务输入全序\
      消除运行不确定性],
    bg: purple.lighten(92%), c: purple)
  line((10.50, 5.71), (10.90, 5.71), stroke: 0.85pt + purple, mark: arrow(purple))
  unit(draw, (10.92, 4.96), (13.98, 6.46),
    tiny[*(2) 免协调执行*\
      各分片按同一全序\
      确定性加锁执行\
      *省去运行期 `2PC`*],
    bg: white, c: purple)

  content((10.70, 4.30), anchor: "center",
    tiny[持锁时长从跨网往返骤降至纯本地内存执行（微秒级）\ 要求预知事务读写键集（读依赖键需前置侦察读）])

  // 象限三 左下 FaRM 单边 RDMA 机架级极低延迟事务 (0 .. 6.96, y: 0.10 .. 3.48)
  rect((0, 0.10), (6.96, 3.48), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + okcol)
  content((3.48, 3.16), anchor: "center", [*FaRM 单边 RDMA 机架级乐观分布式事务*])

  unit(draw, (0.20, 1.18), (6.76, 2.82),
    tiny[*绕过远端内核的硬件直通提交（衔接第 4.2.5 节）*\
      (1) 乐观读后单边 `RDMA` 锁写集，单边 `RDMA READ` 验读集\
      (2) 单边 `RDMA WRITE` 直写多副本电池保护 `NVRAM` 日志\
      零远端内核中断，单机架达数十微秒延迟与百万级吞吐],
    bg: okcol.lighten(90%), c: okcol)

  content((3.48, 0.58), anchor: "center",
    tiny[依托高速无损机架网络与非易失内存，面向机房内极速负载])

  // 象限四 右下 Saga 微服务逆向补偿长事务 (7.22 .. 14.18, y: 0.10 .. 3.48)
  rect((7.22, 0.10), (W, 3.48), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + warn)
  content((10.70, 3.16), anchor: "center", [*Saga 跨异构微服务逆向补偿长事务*])

  unit(draw, (7.42, 1.82), (9.32, 2.82), tiny[*正向 $T_1$*\ 扣减库存\ 本地提交], new: true)
  line((9.34, 2.32), (9.68, 2.32), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (9.70, 1.82), (11.60, 2.82), tiny[*正向 $T_2$*\ 冻结余额\ 本地提交], new: true)
  line((11.62, 2.32), (11.96, 2.32), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (11.98, 1.82), (13.98, 2.82), tiny[*$T_3$ 失败*\ 风控拒付\ 触发补偿], bg: warn.lighten(90%), c: warn)

  line((12.98, 1.80), (11.62, 1.18), stroke: 0.8pt + warn, mark: arrow(warn))
  line((9.68, 1.15), (9.34, 1.15), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (9.70, 0.84), (11.60, 1.48), tiny[幂等补偿 $C_2$], bg: white, c: warn)
  unit(draw, (7.42, 0.84), (9.32, 1.48), tiny[幂等补偿 $C_1$], bg: white, c: warn)

  content((10.70, 0.44), anchor: "center",
    tiny[*放弃隔离性（`I`）暴露中间态*，换取异构服务免长锁高可用])
})
