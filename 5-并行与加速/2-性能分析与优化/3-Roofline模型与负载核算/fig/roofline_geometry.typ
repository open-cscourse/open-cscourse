#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.65
  let oy = 1.20
  let pw = 8.40
  let ph = 5.20
  let rx = ox + 4.40
  let ry = oy + 4.25

  rect((ox, oy), (rx, oy + ph), fill: bad.lighten(95%), stroke: none)
  rect((rx, oy), (ox + pw, oy + ph), fill: accent.lighten(95%), stroke: none)

  for dx in (1.4, 2.9, 4.4, 5.9, 7.4) {
    line((ox + dx, oy), (ox + dx, oy + ph), stroke: (paint: grey.darken(8%), thickness: 0.5pt))
  }
  for dy in (1.2, 2.4, 3.6, 4.8) {
    line((ox, oy + dy), (ox + pw, oy + dy), stroke: (paint: grey.darken(8%), thickness: 0.5pt))
  }

  line((ox, oy), (ox + pw + 0.30, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.30), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.22), anchor: "center", small[算术强度 $I = W \/ Q$（FLOP/B，对数坐标）])
  content((ox - 0.15, oy + ph + 0.52), anchor: "west", small[可达吞吐率 $P_"att"$（GFLOP/s，对数坐标）])

  line((ox, ry - 3.55), (rx, ry), stroke: 1.5pt + bad)
  line((rx, ry), (ox + pw, ry), stroke: 1.5pt + accent)

  line((rx, oy), (rx, ry), stroke: (paint: gold, thickness: 0.9pt, dash: "dashed"))
  circle((rx, ry), radius: 0.11, fill: gold, stroke: 0.7pt + white)

  content((ox + 0.30, ry - 0.80), anchor: "west",
    align(left)[#small(text(fill: bad)[带宽斜坡（斜率 $1$）]) \ #tiny(text(fill: bad)[$P = I times B_"peak"$])])
  content((rx + 0.35, ry + 0.46), anchor: "west",
    align(left)[#small(text(fill: accent)[算力平顶（斜率 $0$）])])
  content((rx, oy - 0.35), anchor: "center", tiny(text(fill: gold)[平衡拐点 $I^* = P_"peak" \/ B_"peak"$]))
  content((ox - 0.14, ry), anchor: "east", tiny[$P_"peak"$])

  let cx1 = 10.65
  let cx2 = 16.75

  box_card(draw, (cx1, 3.95), (cx2, 6.50),
    [#text(fill: bad)[带宽受限区（$I < I^*$）] \ #v(3pt)
     #tiny[吞吐上限 $P_"att" = I times B_"peak"$ \ 算术流水线等待数据到达 \ 唯有缩减访存量 $Q$ 右移可提速]],
    bg: bad.lighten(93%), c: bad, w: 0.85pt)

  box_card(draw, (cx1, 1.10), (cx2, 3.65),
    [#text(fill: accent)[算力受限区（$I >= I^*$）] \ #v(3pt)
     #tiny[吞吐上限 $P_"att" = P_"peak"$ \ 存储带宽供给已不再构成瓶颈 \ 须开启硬件并行单元上移触顶]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)
})
