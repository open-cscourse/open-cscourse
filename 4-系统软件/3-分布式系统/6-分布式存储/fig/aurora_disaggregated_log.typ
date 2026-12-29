#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (6.3, 6.3), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((3.15, 5.85), title_txt[传统主从五重写放大])

  box_node(draw, (0.35, 4.10), (2.95, 5.30),
    [#small[主库引擎]\ #tiny[刷页与双写]],
    bg: white, c: bad)

  box_node(draw, (3.35, 4.10), (5.95, 5.30),
    [#small[备库引擎]\ #tiny[全量重写盘]],
    bg: white, c: bad)

  box_node(draw, (0.35, 1.85), (5.95, 3.40),
    [#small[Redo、16 KiB 脏页、双写]\ #tiny[加 Binlog 与云盘多副本镜像]],
    bg: bad.lighten(93%), c: bad)

  line((2.95, 4.70), (3.35, 4.70), stroke: 0.85pt + bad, mark: arrow(bad))
  line((1.65, 4.10), (2.10, 3.40), stroke: 0.95pt + bad, mark: arrow(bad))
  line((4.65, 4.10), (4.20, 3.40), stroke: 0.95pt + bad, mark: arrow(bad))

  box_node(draw, (0.35, 0.35), (5.95, 1.25),
    [#tiny[网络写放大严重，故障切换慢]],
    bg: white, c: bad, w: 0.7pt)

  rect((6.7, 0.0), (17.1, 6.3), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((11.90, 5.85), title_txt[云原生计算存储分离架构])

  box_node(draw, (7.05, 4.15), (11.75, 5.35),
    [#small[无状态主计算节点]\ #tiny[仅下推 LSN 重做日志]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (12.15, 4.15), (16.75, 5.35),
    [#small[多台只读计算副本]\ #tiny[零冗余毫秒级共享]],
    bg: okc.lighten(91%), c: okc)

  line((11.75, 4.75), (12.15, 4.75), stroke: (paint: okc, thickness: 0.9pt, dash: "dashed"), mark: arrow(okc))

  box_node(draw, (7.05, 1.90), (10.05, 3.35),
    [#small[可用区 1（2 副本）]\ #tiny[顺序写日志]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (10.40, 1.90), (13.40, 3.35),
    [#small[可用区 2（2 副本）]\ #tiny[4/6 写提交]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (13.75, 1.90), (16.75, 3.35),
    [#small[可用区 3（2 副本）]\ #tiny[按 LSN 物化]],
    bg: accent.lighten(91%), c: accent)

  line((8.80, 4.15), (8.55, 3.35), stroke: 1.0pt + accent, mark: arrow(accent))
  line((9.40, 4.15), (11.90, 3.35), stroke: 1.0pt + accent, mark: arrow(accent))
  line((10.00, 4.15), (14.80, 3.35), stroke: 1.0pt + accent, mark: arrow(accent))
  line((15.50, 3.35), (14.60, 4.15), stroke: 0.85pt + okc, mark: arrow(okc))

  box_node(draw, (7.05, 0.35), (16.75, 1.25),
    [#tiny[容忍整可用区故障，快照并发归档至对象存储]],
    bg: white, c: okc, w: 0.7pt)
})
