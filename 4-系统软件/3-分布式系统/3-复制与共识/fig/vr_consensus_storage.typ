// 4.3.3 视图戳复制（VR）单轮正常态与视图切换以及生产共识存储落地架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 视图戳复制（VR）正常态 1-RTT 与 View Change 恢复 (0 .. 6.85, 内框宽 6.41cm -> 每行 <= 22 汉字)
  rect((0, 0.10), (6.85, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.42, 5.88), anchor: "center", [*视图戳复制单轮提交与视图切换*])

  unit(draw, (0.22, 4.18), (6.63, 5.52),
    tiny[*正常模式（View $v$ 稳定主节点）仅需 1 RTT 单轮落盘*\
      主节点分配连续递增 `op-number`，跳过准备阶段直接广播\
      `PrepareOp(v, op, commit)`，收齐 $f$ 备确认即提交],
    new: true)

  line((3.42, 4.18), (3.42, 3.76), stroke: 0.85pt + warn, mark: arrow(warn))
  content((3.58, 3.97), anchor: "west", tiny(text(fill: warn)[旧主失联触发 `v -> v + 1`]))

  unit(draw, (0.22, 2.02), (6.63, 3.74),
    tiny[*视图切换（View Change）基于多数派日志无损接管*\
      1. 备节点递增视图号封存旧视图，向新主发 `DoViewChange`\
      2. 报文携带 `(last_normal_view, log, commit_num)`\
      3. 新主收齐 $>= f+1$ 份日志，选*最高正常视图最长日志*],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.22, 0.28), (6.63, 1.80),
    tiny[*理论同构与承前启后* VR 与 Multi-Paxos 数学同构\
      其显式递增视图号、连续无空洞日志前缀与主单向同步\
      直接启发了第 4.3.4 节 Raft 算法的任期与选举机制],
    bg: white, c: ink)

  // 右栏 共识复制存储在现实大规模系统中的两大工程落地范式 (7.12 .. 14.18, 内框宽 6.60cm -> 每行 <= 23 汉字)
  rect((7.12, 0.10), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.65, 5.88), anchor: "center", [*大规模存储系统的共识落地分层架构*])

  unit(draw, (7.35, 4.62), (13.95, 5.52),
    tiny(text(fill: warn)[*单共识组瓶颈* 全站写流量经单主串行落盘，难横向扩展\
      故生产系统绝不把几十 TB 大文件块塞进单一共识组日志]),
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.35, 2.58), (13.95, 4.40),
    tiny[*范式一 控制面与数据面解耦（如 GFS 与分布式块存储）*\
      `3~5` 节点轻量共识组仅管拓扑配置、元数据与主节点租约\
      海量 `64 MB` 数据块绕开共识日志，直走高带宽数据管道],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (7.35, 0.28), (13.95, 2.36),
    tiny[*范式二 分片多共识组并行（Multi-Raft / Paxos Groups）*\
      将全量键值空间切分为成千上万个 `64~256 MiB` 数据分片\
      *每个分片独立组建 3 副本共识组*，数千主节点散布全集群\
      兼得单分片自动容灾切换与全集群吞吐容量的线性横向扩展],
    bg: purple.lighten(91%), c: purple)
})
