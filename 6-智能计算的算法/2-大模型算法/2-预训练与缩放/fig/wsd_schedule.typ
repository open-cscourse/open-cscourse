#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.60
  let oy = 1.20
  line((ox, oy), (11.95, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.55), stroke: 0.85pt + ink, mark: arrow(ink))

  content((6.75, 0.45), anchor: "center", sm[累计训练步数 $t$])
  content((0.75, 3.45), anchor: "center", sm[学习率\ $eta(t)$])

  // 传统余弦退火对比虚线
  bezier((2.75, 4.65), (8.25, 1.40), (5.05, 4.65), (6.15, 1.40),
    stroke: (paint: slt_s, thickness: 1.0pt, dash: "dashed"))
  content((4.30, 2.10), anchor: "center", sm(text(fill: slt_s)[固定终点余弦退火]))

  // WSD 预热与稳定主干
  line((ox, oy), (2.75, 4.65), stroke: 1.35pt + blue_s)
  line((2.75, 4.65), (9.85, 4.65), stroke: 1.35pt + blue_s)
  line((9.85, 4.65), (11.55, 4.65), stroke: (paint: blue_s, thickness: 1.1pt, dash: "dashed"), mark: arrow(blue_s))
  content((6.45, 5.15), anchor: "center", sm(text(fill: blue_s)[恒定学习率稳定期（无需预设终点）]))

  // 两个按需分叉退火分支
  circle((6.85, 4.65), radius: 0.11, fill: org_s, stroke: none)
  line((6.85, 4.65), (8.15, 1.40), stroke: 1.25pt + org_s)
  content((8.28, 1.65), anchor: "west", sm(text(fill: org_s)[分叉一]))

  circle((9.85, 4.65), radius: 0.11, fill: grn_s, stroke: none)
  line((9.85, 4.65), (11.05, 1.40), stroke: 1.25pt + grn_s)
  content((10.68, 3.10), anchor: "west", sm(text(fill: grn_s)[分叉二]))

  // 右侧说明卡片
  card(draw, (12.40, 3.45), (17.80, 5.10),
    [稳定期不依赖预设总步数\ 主干可无缝追加新语料续训],
    bg: blue_f, st: blue_s)

  card(draw, (12.40, 1.25), (17.80, 2.90),
    [任意检查点分叉快速衰减\ 末段同步切入精选退火语料],
    bg: grn_f, st: grn_s)
})
