#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Three batch regimes noise variance vs hardware utilization (0..8.6, 0..6.5)
  rect((0, 0), (8.6, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.30, 6.02), anchor: "center", small[*批量尺度的方差与硬件吞吐*])

  unit(draw, (0.38, 4.08), (8.22, 5.48),
    align(center)[#text(fill: bad)[*单样本梯度（$B = 1$）*] \
      #tiny[方差 $Sigma$ 大，退化为访存受限向量算子]],
    bg: bad.lighten(94%), c: bad, w: 0.75pt)

  unit(draw, (0.38, 2.26), (8.22, 3.74),
    align(center)[#text(fill: accent)[*适中小批量（$1 < B <= B_"crit"$）*] \
      #tiny[方差 $Sigma / B$ 受控，发挥张量核心高吞吐]],
    new: true, w: 0.85pt)

  unit(draw, (0.38, 0.44), (8.22, 1.92),
    align(center)[*超临界大批量（$B >> B_"crit"$）* \
      #tiny[噪声已耗尽，受最大曲率限制算力倍增]],
    bg: grey, c: ink, w: 0.75pt)

  // Right panel: Critical batch size curve (9.1..17.4, 0..6.5)
  let x2 = 9.1
  rect((x2, 0), (17.4, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x2 + 4.15, 6.02), anchor: "center", small[*临界批量与收敛步数折中*])

  let ox = 10.15
  let oy = 1.90
  line((ox, oy), (16.85, oy), stroke: 0.75pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.30), stroke: 0.75pt + ink, mark: arrow(ink))
  content((13.60, 1.44), anchor: "center", tiny[批大小 $B$（对数）])
  content((ox + 0.15, 5.24), anchor: "west", tiny[收敛步数 $S(B)$])

  // Hyperbolic step curve S(B)
  bezier((10.55, 4.92), (13.45, 2.92), (11.45, 4.15), (12.60, 3.28), stroke: 1.2pt + accent)
  bezier((13.45, 2.92), (16.55, 2.38), (14.35, 2.52), (15.40, 2.40), stroke: 1.2pt + bad)

  line((13.45, oy), (13.45, 4.55), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  circle((13.45, 2.92), radius: 0.09, fill: accent, stroke: none)
  content((13.45, 4.82), anchor: "center", tiny(text(fill: accent)[*临界点 $B_"crit"$*]))

  line((ox, 2.34), (16.55, 2.34), stroke: (paint: bad.lighten(25%), thickness: 0.6pt, dash: "dotted"))
  content((15.55, 2.75), anchor: "center", tiny(text(fill: bad)[下界 $S_min$]))

  unit(draw, (9.48, 0.36), (17.02, 1.14),
    tiny[左侧扩批近似线性省步，右侧边际收益趋零],
    bg: accent.lighten(93%), c: accent, w: 0.65pt)
})
