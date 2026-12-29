// 奇偶二分软匹配动态词元合并（ToMe）与比例注意力对数偏置修正。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：奇偶二分软匹配
  rect((0, 0), (8.65, 6.30), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((4.32, 5.88), anchor: "center", small[奇偶二分软匹配（无多跳链冲突）])
  content((2.05, 5.28), anchor: "center", tiny[偶数源集合 $A$])
  content((6.60, 5.28), anchor: "center", tiny[奇数目标集合 $B$])

  box_node(draw, (0.45, 4.05), (3.65, 4.90), small[背景词元 $a_0$ ($s=1$)], bg: blue_bg, c: blue_s)
  box_node(draw, (0.45, 2.75), (3.65, 3.60), small[背景词元 $a_2$ ($s=1$)], bg: blue_bg, c: blue_s)
  box_node(draw, (0.45, 1.45), (3.65, 2.30), small[前景词元 $a_4$ ($s=1$)], bg: org_bg, c: org_s)

  box_node(draw, (5.00, 4.05), (8.20, 4.90), small[背景目标 $b_1$ ($s=1$)], bg: blue_bg, c: blue_s)
  box_node(draw, (5.00, 2.75), (8.20, 3.60), small[前景目标 $b_3$ ($s=1$)], bg: org_bg, c: org_s)
  box_node(draw, (5.00, 1.45), (8.20, 2.30), small[前景目标 $b_5$ ($s=1$)], bg: org_bg, c: org_s)

  // 前 r = 2 条高相似度单向匹配边（星形子图）
  line((3.65, 4.48), (5.00, 4.55), stroke: 1.1pt + grn_s, mark: arrow(grn_s))
  line((3.65, 3.18), (5.00, 4.35), stroke: 1.1pt + grn_s, mark: arrow(grn_s))
  line((3.65, 1.88), (5.00, 1.88), stroke: (paint: slt_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(slt_s))

  content((4.32, 0.65), anchor: "center", tiny[单出度有向星形子图并行加权平均])

  // 右栏：覆盖权重更新与比例注意力修正
  rect((9.10, 0), (16.15, 6.30), radius: 0.16, fill: slt_bg, stroke: 0.9pt + grn_s)
  content((12.62, 5.88), anchor: "center", small[覆盖权重更新与比例注意力修正])

  box_node(draw, (9.55, 3.45), (15.70, 5.25), small[聚合背景词元 $tilde(b)_1$（覆盖 $s_1 = 3$）\ 保留前景词元 $a_4, b_3, b_5$（$s = 1$）\ 词元总数由 $6$ 压缩至 $4$], bg: grn_bg, c: grn_s)
  line((12.62, 3.45), (12.62, 2.70), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.55, 0.55), (15.70, 2.70), small[比例注意力对数偏置 $+ log s_j$\ $exp(z_j + log s_j) = s_j exp(z_j)$\ 免重训严格保持原始注意力分布], bg: blue_bg, c: blue_s)
})
