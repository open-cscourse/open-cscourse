#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.3, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((4.15, 6.35), small[跨机强透明碰壁])

  box-node(draw, (0.45, 4.40), (7.85, 5.75),
    [#tiny[页级 DSM 4 KiB 伪共享颠簸]\ #tiny[靠孪生页与字节差异合并缓解]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  box-node(draw, (0.45, 2.50), (7.85, 3.95),
    [#tiny[单系统映像（LOCUS / Sprite）]\ #tiny[抢占式透明进程迁移搬运脏页]],
    fill-c: bad.lighten(92%), stroke-c: bad)

  line((4.15, 2.50), (4.15, 1.85), stroke: 0.9pt + bad, mark: arrow(bad))

  box-node(draw, (0.45, 0.40), (7.85, 1.85),
    [#tiny[残余依赖仍须跨网回调主节点]\ #tiny[延迟悬崖与局部死机难透明抹平]],
    fill-c: white, stroke-c: bad)

  rect((8.9, 0.0), (17.5, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((13.20, 6.35), small[私有命名空间与集群资源内核])

  box-node(draw, (9.35, 4.25), (17.05, 5.75),
    [#tiny[Plan 9：9P 协议导出 `/proc` 与 `/net`]\ #tiny[`rfork` 克隆私有命名空间挂载]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((11.20, 4.25), (11.20, 3.45), stroke: 0.95pt + okc, mark: arrow(okc))
  line((15.20, 4.25), (15.20, 3.45), stroke: 0.95pt + okc, mark: arrow(okc))

  box-node(draw, (9.35, 2.00), (13.05, 3.45),
    [#tiny[单机内核舱壁]\ #tiny[Linux 容器隔离]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  box-node(draw, (13.35, 2.00), (17.05, 3.45),
    [#tiny[集群资源内核]\ #tiny[Borg / K8s / Ray]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  box-node(draw, (9.35, 0.40), (17.05, 1.65),
    [#tiny[无状态容器异地拉起替代裸迁移]\ #tiny[用户态显式编排调度与容错]],
    fill-c: white, stroke-c: okc)
})
