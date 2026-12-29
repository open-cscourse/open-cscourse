#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Top band: SFT loss masking & tool schema check
  content((0.0, 6.65), anchor: "west", text(weight: "bold", fill: blue_s)[有监督微调：仅对助手回复词元计算交叉熵梯度])

  cbox(draw, (0.0, 4.80), (4.1, 6.10), gry_s, gry_f, [
    #text(size: 7.5pt)[*系统与用户提示*\ 损失掩码（0）]
  ])
  line((4.1, 5.45), (4.65, 5.45), stroke: 0.9pt + gry_s, mark: arr(gry_s))

  cbox(draw, (4.7, 4.80), (8.5, 6.10), gry_s, gry_f, [
    #text(size: 7.5pt)[*工具返回观察*\ 损失掩码（0）]
  ])
  line((8.5, 5.45), (9.05, 5.45), stroke: 0.9pt + blue_s, mark: arr(blue_s))

  cbox(draw, (9.1, 4.80), (13.4, 6.10), blue_s, blue_f, [
    #text(size: 7.5pt)[*助手回复词元*\ 反向传播（1）]
  ])
  line((13.4, 5.45), (13.95, 5.45), stroke: 0.9pt + grn_s, mark: arr(grn_s))

  cbox(draw, (14.0, 4.80), (17.75, 6.10), grn_s, grn_f, [
    #text(size: 7.4pt)[*JSON 模式校验*\ 剥离脏轨迹]
  ])

  // Bottom band: Preference alignment IAA + length-balanced debiasing
  content((0.0, 3.90), anchor: "west", text(weight: "bold", fill: grn_s)[成对偏好对齐：信度准入与长度分层配平])

  cbox(draw, (0.0, 1.65), (3.8, 3.35), gry_s, gry_f, [
    *候选偏好对*\
    #text(size: 7.5pt)[$(x, y_w, y_l)$]
  ])
  line((3.8, 2.50), (4.45, 2.50), stroke: 0.95pt + blue_s, mark: arr(blue_s))

  cbox(draw, (4.5, 1.65), (8.8, 3.35), blue_s, blue_f, [
    *标注信度门禁*\
    #text(size: 7.4pt)[Kappa $>= 0.60$\ 或宪法量表]
  ])
  line((8.8, 2.50), (9.45, 2.50), stroke: 0.95pt + grn_s, mark: arr(grn_s))

  cbox(draw, (9.5, 1.65), (13.9, 3.35), grn_s, grn_f, [
    *长度配平去偏*\
    #text(size: 7.4pt)[优劣均长持平\ 注入反阿谀对]
  ])
  line((13.9, 2.50), (14.55, 2.50), stroke: 0.95pt + grn_s, mark: arr(grn_s))

  cbox(draw, (14.6, 1.65), (17.75, 3.35), grn_s, grn_f, [
    *无偏训练集*\
    #text(size: 7.4pt)[DPO / 奖励]
  ])

  line((6.65, 1.65), (6.65, 0.95), stroke: 0.85pt + org_s, mark: arr(org_s))
  line((11.7, 1.65), (11.7, 0.95), stroke: 0.85pt + org_s, mark: arr(org_s))
  cbox(draw, (5.0, 0.0), (13.4, 0.90), org_s, org_f, [
    #text(size: 7.4pt, fill: org_s)[*剔除低信度噪声与长度悬殊废话对*]
  ])
})
