#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.5, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((8.75, 6.58), small[NAT 打洞：STUN 发现、ICE 直连穿透与 TURN 中继兜底])

  box-node(draw, (2.40, 4.65), (8.45, 6.05),
    [#tiny[1. STUN 探测与 ICE 信令]\ #tiny[互换公网映射 IP 与端口]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  box-node(draw, (9.05, 4.65), (15.10, 6.05),
    [#tiny[3. TURN 公网中继节点]\ #tiny[对称 NAT 端口变迁时兜底]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  box-node(draw, (0.35, 2.25), (3.45, 3.65),
    [#tiny[内网节点 A]\ #tiny[`10.0.0.2`]],
    fill-c: white)

  box-node(draw, (3.85, 2.25), (7.35, 3.65),
    [#tiny[网关 NAT A]\ #tiny[`203.0.113.5`]],
    fill-c: white, stroke-c: accent)

  box-node(draw, (10.15, 2.25), (13.65, 3.65),
    [#tiny[网关 NAT B]\ #tiny[`198.51.100.9`]],
    fill-c: white, stroke-c: accent)

  box-node(draw, (14.05, 2.25), (17.15, 3.65),
    [#tiny[内网节点 B]\ #tiny[`192.168.1.8`]],
    fill-c: white)

  line((3.45, 2.95), (3.85, 2.95), stroke: 0.9pt + ink, mark: arrow(ink))
  line((14.05, 2.95), (13.65, 2.95), stroke: 0.9pt + ink, mark: arrow(ink))

  line((5.10, 3.65), (5.10, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.30, 3.65), (6.90, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))

  line((6.30, 3.65), (10.60, 4.65), stroke: (paint: amb, thickness: 0.85pt, dash: "dashed"), mark: arrow(amb))
  line((12.40, 4.65), (12.40, 3.65), stroke: (paint: amb, thickness: 0.85pt, dash: "dashed"), mark: arrow(amb))

  line((7.35, 3.10), (10.15, 3.10), stroke: 1.15pt + okc, mark: arrow(okc))
  line((10.15, 2.78), (7.35, 2.78), stroke: 1.15pt + okc, mark: arrow(okc))

  box-node(draw, (1.80, 0.32), (15.70, 1.92),
    [#tiny[2. 圆锥型 NAT 两侧并发向对方公网端点发 UDP 包]\ #tiny[在网关状态表凿出放行针孔，建立端到端直连通道]],
    fill-c: okc.lighten(90%), stroke-c: okc)
})
