#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Left: Execution-guided k-way rejection sampling
  cbox(draw, (0.0, 2.35), (3.3, 4.55), gry_s, gry_f, [
    *高难题目 $x$*\
    #text(size: 7.4pt)[温度 $T > 0$\ 并行采样 $k$ 路]
  ])

  line((3.3, 4.00), (4.3, 5.10), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  line((3.3, 3.45), (4.3, 3.45), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  line((3.3, 2.90), (4.3, 1.80), stroke: 0.85pt + blue_s, mark: arr(blue_s))

  cbox(draw, (4.4, 4.55), (7.2, 5.65), blue_s, blue_f, [#text(size: 7.5pt)[候选轨迹 $y_1$]])
  cbox(draw, (4.4, 2.90), (7.2, 4.00), blue_s, blue_f, [#text(size: 7.5pt)[候选轨迹 $y_2$]])
  cbox(draw, (4.4, 1.25), (7.2, 2.35), blue_s, blue_f, [#text(size: 7.5pt)[候选轨迹 $y_k$]])

  line((7.2, 5.10), (8.2, 4.10), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  line((7.2, 3.45), (8.2, 3.45), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  line((7.2, 1.80), (8.2, 2.80), stroke: 0.85pt + blue_s, mark: arr(blue_s))

  cbox(draw, (8.3, 2.30), (12.1, 4.60), grn_s, grn_f, [
    *确定性外部验证器*\
    #text(size: 7.4pt)[编译器加单元测试\ 符号与形式化核验]
  ])

  line((10.2, 4.60), (10.2, 5.40), stroke: 0.95pt + grn_s, mark: arr(grn_s))
  cbox(draw, (7.9, 5.45), (12.5, 6.65), grn_s, grn_f, [
    #text(size: 7.5pt, weight: "bold", fill: grn_s)[$V = 1$：锁定正确长链入训]
  ])

  line((10.2, 2.30), (10.2, 1.50), stroke: 0.95pt + org_s, mark: arr(org_s))
  cbox(draw, (7.9, 0.25), (12.5, 1.45), org_s, org_f, [
    #text(size: 7.5pt, weight: "bold", fill: org_s)[$V = 0$：丢弃幻觉与报错解]
  ])

  // Right: pass@k saturation curve card (p = 0.05)
  rect((13.0, 0.25), (17.75, 6.65), radius: 0.14, fill: gry_f, stroke: 0.9pt + gry_s)
  content((15.38, 6.15), text(size: 8pt, weight: "bold")[单次成功率 $p = 0.05$])
  content((15.38, 5.55), text(size: 7.4pt)[$"pass@"k = 1 - (1 - p)^k$])

  line((13.8, 1.40), (17.25, 1.40), stroke: 0.8pt + ink, mark: arr(ink))
  line((13.8, 1.40), (13.8, 4.95), stroke: 0.8pt + ink, mark: arr(ink))

  line(
    (13.85, 1.56),
    (14.30, 2.88),
    (14.80, 3.69),
    (15.40, 4.18),
    (16.10, 4.46),
    (16.95, 4.58),
    stroke: 1.5pt + blue_s,
  )
  circle((13.85, 1.56), radius: 0.08, fill: org_s, stroke: none)
  circle((16.95, 4.58), radius: 0.09, fill: grn_s, stroke: none)

  content((14.70, 1.85), text(size: 7.2pt, fill: org_s)[$k=1$: 5%])
  content((15.95, 4.88), text(size: 7.2pt, fill: grn_s)[$k=64$: 96.3%])
  content((15.50, 0.82), text(size: 7.3pt)[采样路数 $k$（边际递减）])
})
