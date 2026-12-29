#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (7.5, 8.0), radius: 0.16, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((3.75, 7.45), anchor: "center", text(fill: accent)[理想缓存与红蓝卵石下界])

  box_node(draw, (0.4, 5.45), (3.3, 6.85),
    small[#text(fill: bad)[快速缓存] \ #tiny[容量 $M$（红石）]],
    bg: bad.lighten(91%), c: bad)
  box_node(draw, (4.2, 5.45), (7.1, 6.85),
    small[#text(fill: accent)[慢速主存] \ #tiny[无界（蓝石）]],
    bg: white, c: accent)
  line((3.35, 6.30), (4.15, 6.30), stroke: 0.9pt + ink, mark: arrow(ink))
  line((4.15, 5.95), (3.35, 5.95), stroke: 0.9pt + ink, mark: arrow(ink))
  content((3.75, 6.62), anchor: "center", tiny[行宽 $B$])

  box_node(draw, (0.4, 2.55), (7.1, 4.95),
    tiny[高瘦假设 $M = Omega(B^2)$ \
      单轮片上元素不超 $2 M$ \
      几何体积界限单轮算 $O(M^(3\/2))$ 次 \
      总计需 $Omega(N^3 \/ M^(3\/2))$ 轮传输],
    bg: white, c: ink.lighten(30%))

  box_node(draw, (0.4, 0.55), (7.1, 2.10),
    small[#text(fill: bad)[$Q(N; M, B) = Omega(N^3 / (B sqrt(M)))$] \
      #tiny[扫描 $Theta(N \/ B)$，转置 $Theta(N^2 \/ B)$]],
    bg: gold.lighten(91%), c: gold)

  rect((8.0, 0), (17.5, 8.0), radius: 0.16, fill: okcol.lighten(95%), stroke: 0.85pt + okcol)
  content((12.75, 7.45), anchor: "center", text(fill: okcol)[递归二分缓存无关分治树])

  let cx = 12.75
  box_node(draw, (cx - 3.0, 6.15), (cx + 3.0, 6.95),
    tiny[根规模 $N$（代码不含容量参数 $M$）], bg: white, c: ink)

  line((8.4, 5.75), (17.1, 5.75), stroke: (paint: purple, thickness: 0.85pt, dash: "dashed"))
  content((17.05, 5.96), anchor: "east", tiny(text(fill: purple)[命中 L3 边界 $M_3$]))

  let lv1 = (cx - 2.0, cx + 2.0)
  for x in lv1 {
    line((cx, 6.15), (x, 5.38), stroke: 0.8pt + ink, mark: arrow(ink))
    box_node(draw, (x - 1.55, 4.58), (x + 1.55, 5.38),
      tiny[折半块 $N \/ 2$], bg: purple.lighten(90%), c: purple)
  }

  line((8.4, 4.18), (17.1, 4.18), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
  content((17.05, 4.39), anchor: "east", tiny(text(fill: accent)[命中 L2 边界 $M_2$]))

  let lv2 = (cx - 3.0, cx - 1.0, cx + 1.0, cx + 3.0)
  for idx in range(4) {
    let px = if idx < 2 { lv1.at(0) } else { lv1.at(1) }
    let x = lv2.at(idx)
    line((px, 4.58), (x, 3.82), stroke: 0.75pt + ink, mark: arrow(ink))
    box_node(draw, (x - 0.85, 3.05), (x + 0.85, 3.82),
      tiny[$N \/ 4$ 块], bg: accent.lighten(88%), c: accent)
  }

  line((8.4, 2.66), (17.1, 2.66), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"))
  content((17.05, 2.87), anchor: "east", tiny(text(fill: okcol)[命中 L1 边界 $3 n_0^2 <= M_1$]))

  for idx in range(4) {
    let x = lv2.at(idx)
    line((x, 3.05), (x, 2.32), stroke: 0.75pt + okcol, mark: arrow(okcol))
    box_node(draw, (x - 0.85, 1.55), (x + 0.85, 2.32),
      tiny[常驻叶核], bg: okcol.lighten(84%), c: okcol)
  }

  box_node(draw, (8.4, 0.45), (17.1, 1.25),
    tiny[无参代码在所有缓存层同步达到 $Theta(N^3 \/ (B sqrt(M_k)))$],
    bg: white, c: okcol)
})
