#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.1, 6.3), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((4.05, 5.85), title_txt[一致性哈希环与虚拟节点扩容])

  circle((4.05, 3.45), radius: 1.38, fill: white, stroke: 1.1pt + accent)
  content((4.05, 3.65), [#tiny[顺时针寻址]])
  content((4.05, 3.22), [#tiny[跳过同机令牌]])

  box_node(draw, (2.95, 4.62), (5.15, 5.40), [#tiny[N1#0]], bg: accent.lighten(91%), c: accent)
  box_node(draw, (5.30, 3.05), (7.80, 3.85), [#tiny[N5#0 新入环]], bg: okc.lighten(91%), c: okc)
  box_node(draw, (2.95, 1.50), (5.15, 2.28), [#tiny[N2#7]], bg: accent.lighten(91%), c: accent)
  box_node(draw, (0.45, 3.05), (2.80, 3.85), [#tiny[N3#4]], bg: accent.lighten(91%), c: accent)

  box_node(draw, (0.35, 0.35), (7.75, 1.25),
    [#tiny[百级虚拟节点熨平冷热，扩容仅迁移 1/N 键]],
    bg: white, c: accent, w: 0.7pt)

  rect((8.5, 0.0), (17.1, 6.3), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((12.80, 5.85), title_txt[范围分片分裂与单调纪元迁移])

  box_node(draw, (8.85, 4.35), (16.75, 5.40),
    [#small[Raft 配置主服务（推进纪元 e 至 e+1）]],
    bg: amb.lighten(92%), c: amb)

  box_node(draw, (8.85, 1.80), (12.50, 3.75),
    [#small[源 Raft 组 G1]\ #tiny[1. 冻结旧纪元拒写]\ #tiny[导出静默快照]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (13.10, 1.80), (16.75, 3.75),
    [#small[目标 Raft 组 G2]\ #tiny[2. 幂等安装快照]\ #tiny[3. 激活 e+1 接写]],
    bg: okc.lighten(91%), c: okc)

  line((10.68, 4.35), (10.68, 3.75), stroke: 0.85pt + amb, mark: arrow(amb))
  line((14.92, 4.35), (14.92, 3.75), stroke: 0.85pt + amb, mark: arrow(amb))
  line((12.50, 2.78), (13.10, 2.78), stroke: 1.1pt + accent, mark: arrow(accent))

  box_node(draw, (8.85, 0.35), (16.75, 1.25),
    [#tiny[保序支持区间扫描，纪元护栏根除双组脑裂]],
    bg: white, c: okc, w: 0.7pt)
})
