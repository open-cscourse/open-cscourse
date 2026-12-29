#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Left seed pool
  cbox(draw, (0.0, 1.75), (4.0, 5.25), gry_s, gry_f, [
    *原始素材与种子池*\
    #text(size: 7.5pt)[散乱网页片段与\ 人工种子指令]
  ])

  // Three synthesis branches
  line((4.0, 4.45), (5.5, 5.85), stroke: 0.95pt + blue_s, mark: arr(blue_s))
  line((4.0, 3.50), (5.5, 3.50), stroke: 0.95pt + blue_s, mark: arr(blue_s))
  line((4.0, 2.55), (5.5, 1.15), stroke: 0.95pt + blue_s, mark: arr(blue_s))

  cbox(draw, (5.6, 4.95), (10.8, 6.75), blue_s, blue_f, [
    *教材化知识重写*\
    #text(size: 7.5pt)[概念定义、分步推导与例题]
  ])

  cbox(draw, (5.6, 2.60), (10.8, 4.40), blue_s, blue_f, [
    *指令深度演化*\
    #text(size: 7.5pt)[追加多维约束与因果推演]
  ])

  cbox(draw, (5.6, 0.25), (10.8, 2.05), blue_s, blue_f, [
    *指令广度演化*\
    #text(size: 7.5pt)[跨领域迁移拓展长尾主题]
  ])

  // Converge to quality filter
  line((10.8, 5.85), (12.3, 4.30), stroke: 0.95pt + blue_s, mark: arr(blue_s))
  line((10.8, 3.50), (12.3, 3.50), stroke: 0.95pt + blue_s, mark: arr(blue_s))
  line((10.8, 1.15), (12.3, 2.70), stroke: 0.95pt + blue_s, mark: arr(blue_s))

  cbox(draw, (12.4, 2.45), (17.8, 4.55), grn_s, grn_f, [
    *相似度去重与准入*\
    #text(size: 7.5pt)[ROUGE-L 过滤近似指令]
  ])

  // Downward rejection of degenerate prompts
  line((15.1, 2.45), (15.1, 1.55), stroke: 0.9pt + org_s, mark: arr(org_s))
  cbox(draw, (12.4, 0.15), (17.8, 1.50), org_s, org_f, [
    #text(size: 7.6pt, fill: org_s)[*淘汰无解与语义退化样本*]
  ])

  // Feedback loop back to seed pool
  line((15.1, 4.55), (15.1, 7.35), (2.0, 7.35), (2.0, 5.25), stroke: (paint: grn_s, thickness: 0.85pt, dash: "dashed"), mark: arr(grn_s))
  content((8.5, 7.72), text(size: 7.5pt, fill: grn_s)[合格新任务回流扩充种子池])
})
