#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.1, 6.4), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))

  box_node(draw, (0.40, 4.35), (6.10, 5.95),
    [#small[追加写客户端]\ #tiny[缓存块位置，直连推流旁路主节点]],
    bg: white, c: accent)

  box_node(draw, (9.80, 4.35), (16.70, 5.95),
    [#small[单逻辑主节点 Master]\ #tiny[内存驻留命名空间，靠心跳重建位置]],
    bg: amb.lighten(92%), c: amb)

  line((6.10, 5.30), (9.80, 5.30), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  line((9.80, 4.95), (6.10, 4.95), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  content((7.95, 5.65), [#tiny[轻量元数据查询]])

  box_node(draw, (0.40, 1.35), (5.30, 3.05),
    [#small[最近从块 CS1]\ #tiny[64 MiB 块，直通流水转发]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (6.10, 1.35), (11.00, 3.05),
    [#small[主块副本 CS2（Primary）]\ #tiny[持 60s 租约，分配全局偏移 off]],
    bg: okc.lighten(91%), c: okc)

  box_node(draw, (11.80, 1.35), (16.70, 3.05),
    [#small[远端从块 CS3]\ #tiny[按指定偏移 off 落盘校验]],
    bg: accent.lighten(91%), c: accent)

  line((2.50, 4.35), (2.50, 3.05), stroke: 1.3pt + accent, mark: arrow(accent))
  line((5.30, 2.20), (6.10, 2.20), stroke: 1.3pt + accent, mark: arrow(accent))
  line((11.00, 2.20), (11.80, 2.20), stroke: 1.3pt + accent, mark: arrow(accent))

  line((12.40, 4.35), (9.60, 3.05), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  content((13.20, 3.70), [#tiny[授予主块租约]])

  line((4.60, 4.35), (7.40, 3.05), stroke: (paint: okc, thickness: 0.95pt, dash: "dashed"), mark: arrow(okc))
  content((7.85, 3.75), [#tiny[触发原子追加]])

  box_node(draw, (0.40, 0.30), (16.70, 1.00),
    [#tiny[实线为最近网络拓扑链式数据流水，虚线为主块租约定序控制流]],
    bg: white, c: ink.lighten(40%), w: 0.6pt)
})
