// 4.3.9 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  unit(draw, (0.0, 3.30), (14.0, 4.00),
    [#small[*承接 4.1.9 页保护、4.3.2 最终一致与 4.3.6 一致性哈希*，跨越无中心广域协同与透明共享系统边界]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  unit(draw, (0.00, 1.05), (2.56, 2.92),
    [#small[*一、弱连接复制*]\ #tiny[推拉反熵二次收敛]\ #tiny[Bayou 暂定与提交]\ #tiny[Merkle 树与 CRDT]],
    bg: white)

  unit(draw, (2.86, 1.05), (5.42, 2.92),
    [#small[*二、对等网与 DHT*]\ #tiny[非结构化洪泛局限]\ #tiny[Chord 指状表路由]\ #tiny[Kademlia 异或桶]],
    new: true)

  unit(draw, (5.72, 1.05), (8.28, 2.92),
    [#small[*三、对等存储分发*]\ #tiny[内容寻址 Merkle 图]\ #tiny[稀缺优先与互惠畅通]\ #tiny[CDN 边缘分层回源]],
    new: true)

  unit(draw, (8.58, 1.05), (11.14, 2.92),
    [#small[*四、共享内存抽象*]\ #tiny[页级缺页与伪共享]\ #tiny[惰性释放孪生差异]\ #tiny[RDMA 解聚内存池]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (11.44, 1.05), (14.00, 2.92),
    [#small[*五、分布式内核*]\ #tiny[单一系统映像光谱]\ #tiny[进程迁移残余依赖]\ #tiny[Plan 9 与容器演进]],
    bg: okc.lighten(90%), c: okc)

  line((2.56, 1.98), (2.86, 1.98), stroke: 1.0pt + accent, mark: arrow(accent))
  line((5.42, 1.98), (5.72, 1.98), stroke: 1.0pt + accent, mark: arrow(accent))
  line((8.28, 1.98), (8.58, 1.98), stroke: 1.0pt + amb, mark: arrow(amb))
  line((11.14, 1.98), (11.44, 1.98), stroke: 1.0pt + okc, mark: arrow(okc))

  line((7.00, 3.30), (7.00, 2.95), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((7.00, 1.05), (7.00, 0.75), stroke: 0.9pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.05), (14.0, 0.75),
    [#small[*贯通 4.1.13 容器命名空间与 4.3.8 集群编排演进*，并为 *4.3.10 拜占庭容错与区块链对等网络*奠基]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
