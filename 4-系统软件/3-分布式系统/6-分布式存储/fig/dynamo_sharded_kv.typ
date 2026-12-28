// 4.3.6 Dynamo 一致性哈希无主 AP 键值对比强一致配置纪元分片迁移。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏
  rect((0.0, 0.0), (6.70, 5.25), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.35, 4.95), [*Dynamo 虚拟节点哈希环与宽松法定人数*])

  // 一致性哈希环示意
  circle((2.15, 3.10), radius: 1.25, fill: white, stroke: 1.0pt + accent)
  content((2.15, 3.25), [#tiny[*一致性哈希环*]])
  content((2.15, 2.92), [#tiny[$[0, 2^(32)-1)$]])

  unit(draw, (1.70, 4.15), (2.60, 4.60), [#tiny[*`A_v1`*]], new: true)
  unit(draw, (3.15, 2.88), (4.05, 3.33), [#tiny[*`B_v2` 故障*]], bg: warn.lighten(90%), c: warn)
  unit(draw, (1.70, 1.60), (2.60, 2.05), [#tiny[*`C_v1`*]], new: true)
  unit(draw, (0.25, 2.88), (1.15, 3.33), [#tiny[*`D_v3` 替补*]], bg: okc.lighten(90%), c: okc)

  unit(draw, (4.25, 3.35), (6.50, 4.55),
    [#tiny[*偏好列表 `(A,B,C)`*]\ #tiny[`N=3, W=2, R=2`]\ #tiny[`B` 断联顺延写 `D`]\ #tiny[附带提示 `hint->B`]],
    bg: white)

  unit(draw, (4.25, 1.75), (6.50, 3.05),
    [#tiny[*最终一致收敛闭环*]\ #tiny[恢复后提示移交回 `B`]\ #tiny[向量时钟保留并发分支]\ #tiny[读修复与 Merkle 反熵]],
    bg: amb.lighten(92%), c: amb)

  unit(draw, (0.25, 0.25), (6.50, 1.15),
    [#tiny[*虚拟节点均衡冷热并将扩缩容迁移压至 $O(1 slash N)$*]\ #tiny[牺牲瞬时强一致，优先保障永远可写高可用（AP）]],
    bg: white, c: accent, w: 0.6pt)

  // 右栏
  rect((7.00, 0.0), (13.90, 5.25), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.45, 4.95), [*强一致分片键值服务与防脑裂在线迁移*])

  unit(draw, (7.30, 3.70), (13.60, 4.58),
    [#small[*Raft 配置主服务*]\ #tiny[维护单调配置纪元 `epoch`（`e -> e+1`）与分片路由表]],
    bg: amb.lighten(92%), c: amb)

  unit(draw, (7.25, 1.80), (10.15, 3.12),
    [#small[*源分片 Raft 组 G1*]\ #tiny[1. 提交 `Freeze(S, e+1)`]\ #tiny[拒绝一切旧纪元写入请求]\ #tiny[导出一致性快照给 G2]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (10.75, 1.80), (13.65, 3.12),
    [#small[*目标分片 Raft 组 G2*]\ #tiny[2. 幂等安装快照至本地]\ #tiny[3. 激活新纪元 `e+1` 服务]\ #tiny[随后通知 G1 回收旧分片]],
    bg: okc.lighten(90%), c: okc)

  line((8.70, 3.70), (8.70, 3.12), stroke: 0.85pt + amb, mark: arrow(amb))
  line((12.20, 3.70), (12.20, 3.12), stroke: 0.85pt + amb, mark: arrow(amb))
  line((10.15, 2.46), (10.75, 2.46), stroke: 1.1pt + accent, mark: arrow(accent))

  unit(draw, (7.25, 0.25), (13.65, 1.20),
    [#tiny[*单调配置纪元屏障根除迁移期双分片脑裂*]\ #tiny[各范围或哈希分片内部独立运行 Raft 兑现线性一致]],
    bg: white, c: okc, w: 0.6pt)
})
