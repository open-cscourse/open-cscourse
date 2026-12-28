// 4.3.6 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  unit(draw, (0.0, 3.25), (13.8, 3.93),
    [#small[*承接 4.1 单机文件崩溃一致性与 4.3.1 至 4.3.5 RPC、一致性、共识及事务*，构筑大规模持久化存储底座]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  unit(draw, (0.0, 1.05), (3.18, 2.88),
    [*一、文件与块共享*\ #tiny[NFS 无状态幂等服务]\ #tiny[关闭至打开弱一致性]\ #tiny[Frangipani 锁与日志]],
    bg: white)

  unit(draw, (3.54, 1.05), (6.72, 2.88),
    [*二、大规模追加文件*\ #tiny[GFS 控制数据面分离]\ #tiny[流水推送与主块租约]\ #tiny[原子追加与纠删码演进]],
    new: true)

  unit(draw, (7.08, 1.05), (10.26, 2.88),
    [*三、无主与分片键值*\ #tiny[一致性哈希与虚拟节点]\ #tiny[Dynamo 宽松法定人数]\ #tiny[纪元防护在线分片迁移]],
    new: true)

  unit(draw, (10.62, 1.05), (13.80, 2.88),
    [*四、云原生数据库*\ #tiny[传统主从五重写放大]\ #tiny[Aurora 日志即数据库]\ #tiny[4/6 多数派与 LSN 物化]],
    bg: okc.lighten(90%), c: okc)

  line((3.18, 1.96), (3.54, 1.96), stroke: 1.0pt + accent, mark: arrow(accent))
  line((6.72, 1.96), (7.08, 1.96), stroke: 1.0pt + accent, mark: arrow(accent))
  line((10.26, 1.96), (10.62, 1.96), stroke: 1.0pt + accent, mark: arrow(accent))

  line((6.90, 3.25), (6.90, 2.91), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((12.21, 1.05), (12.21, 0.73), stroke: 0.9pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.05), (13.8, 0.73),
    [#small[*支撑下游 4.3.7 大数据批流计算、4.3.8 网站云架构与 8.3 数据智能系统*的海量容错持久化数据面]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
