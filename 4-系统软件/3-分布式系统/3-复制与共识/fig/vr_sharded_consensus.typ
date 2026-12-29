#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 3.9), (8.0, 6.6),
    small[视图戳复制稳态（视图 $v$ 主节点）\ 跳过准备阶段，分配连续 `op_num`\ 单轮广播 `PrepareOp`（1 RTT）满多数派提交],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.0, 0.4), (8.0, 3.1),
    small[主失联视图切换（`v -> v+1`）\ 新主收集多数派 `DoViewChange`\ 选最高正常视图最长日志截断孤立尾部],
    bg: okcol.lighten(90%), c: okcol)

  line((4.0, 3.9), (4.0, 3.1), stroke: 0.85pt + bad, mark: arrow(bad))

  boxnode(draw, (8.8, 3.9), (16.8, 6.6),
    small[架构一：控制面与数据面解耦\ 轻量共识组仅存元数据与主租约\ 大块数据直走高带宽流式管道],
    bg: muted, c: ink)

  boxnode(draw, (8.8, 0.4), (16.8, 3.1),
    small[架构二：分片多共识组并行\ 键空间切分为数千细粒度分片\ 每分片独立 3 副本共识组散布全集群],
    bg: purple.lighten(92%), c: purple)
})
