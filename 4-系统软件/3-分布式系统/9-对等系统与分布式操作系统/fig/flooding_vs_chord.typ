#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (7.6, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.80, 6.55), small[非结构化泛洪：风暴与盲区])

  box-node(draw, (0.50, 4.80), (2.50, 5.70), tiny[查询源 Q], fill-c: accent.lighten(90%), stroke-c: accent)
  box-node(draw, (3.15, 5.00), (5.05, 5.85), tiny[邻居 A], fill-c: white)
  box-node(draw, (3.15, 3.55), (5.05, 4.40), tiny[邻居 B], fill-c: white)
  box-node(draw, (0.50, 2.80), (2.50, 3.65), tiny[邻居 C], fill-c: white)
  box-node(draw, (5.35, 2.35), (7.25, 3.50), [#tiny[超 TTL]\ #tiny[冷门项]], fill-c: muted, stroke-c: bad)

  line((2.50, 5.30), (3.15, 5.42), stroke: 0.85pt + bad, mark: arrow(bad))
  line((2.50, 5.00), (3.15, 4.10), stroke: 0.85pt + bad, mark: arrow(bad))
  line((1.50, 4.80), (1.50, 3.65), stroke: 0.85pt + bad, mark: arrow(bad))
  line((4.10, 5.00), (4.10, 4.40), stroke: 0.85pt + bad, mark: arrow(bad))
  line((2.50, 3.25), (3.15, 3.85), stroke: 0.85pt + bad, mark: arrow(bad))

  box-node(draw, (0.35, 0.40), (7.25, 1.85),
    [#tiny[泛洪广播引发 $O(N)$ 冗余报文]\ #tiny[受 TTL 截断难寻远端稀有项]],
    fill-c: bad.lighten(92%), stroke-c: bad)

  rect((8.1, 0.0), (17.5, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((12.80, 6.55), small[结构化 Chord：指状表对数跳寻址])

  let cx = 10.95
  let cy = 4.10
  let r = 1.82
  circle((cx, cy), radius: r, stroke: 0.9pt + ink.lighten(40%), fill: white)

  let pt(id, rad) = {
    let ang = (90.0 - id * 360.0 / 64.0) * 1deg
    (cx + rad * calc.cos(ang), cy + rad * calc.sin(ang))
  }

  for (id, col) in ((4, accent), (14, ink), (21, ink), (32, ink), (38, amb), (48, amb), (56, okc)) {
    let p = pt(id, r)
    box-node(draw, (p.at(0) - 0.50, p.at(1) - 0.30), (p.at(0) + 0.50, p.at(1) + 0.30),
      tiny[#("N" + str(id))], fill-c: col.lighten(88%), stroke-c: col, radius: 0.12)
  }

  box-node(draw, (cx + 0.20, cy - 0.42), (cx + 1.24, cy + 0.18),
    tiny[K=54], fill-c: bad.lighten(92%), stroke-c: bad, radius: 0.10)

  line(pt(4, r - 0.42), pt(38, r - 0.42), stroke: 1.05pt + accent, mark: arrow(accent))
  line(pt(38, r - 0.42), pt(48, r - 0.42), stroke: 1.0pt + amb, mark: arrow(amb))
  line(pt(48, r - 0.42), pt(56, r - 0.42), stroke: (paint: okc, thickness: 0.95pt, dash: "dashed"), mark: arrow(okc))

  box-node(draw, (13.65, 2.25), (17.15, 5.90),
    [#tiny[N4 指状路由表]\ #tiny[+1..+8 → N14]\ #tiny[+16 → N21]\ #tiny[+32 → N38]\ #tiny[查 54: 4→38→48]\ #tiny[返回后继 N56]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  box-node(draw, (8.50, 0.40), (17.15, 1.85),
    [#tiny[$O(log N)$ 倍增邻居每次折半环距]\ #tiny[期望 $1/2 log_2 N$ 跳达标，后台稳定化护环]],
    fill-c: okc.lighten(90%), stroke-c: okc)
})
