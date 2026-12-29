// 高维梯度对齐对抗扰动累加放大机理与后训练对齐越狱绕过图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半区 0..6.75 高维内积对抗扰动
  rect((0, 0), (6.75, 7.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.375, 7.28), anchor: "center", text(fill: accent)[*高维线性内积对抗扰动放大效应*])

  unit(draw, (0.25, 5.65), (6.50, 6.90),
    align(center)[#small[*干净输入向量 $x in RR^d$（$d = 4096, |w_j| = 0.05$）*]\
      #tiny[原始分类得分 $z_"clean" = w^top x + b = +3.0$，正类置信度 $95.3%$]],
    bg: safe.lighten(92%), c: safe)

  line((1.75, 5.65), (1.75, 5.02), stroke: 0.8pt + safe, mark: arrow(safe))
  line((5.00, 5.65), (5.00, 5.02), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.25, 2.55), (3.25, 5.00),
    align(center)[#small[*随机符号微扰*]\
      #tiny[$delta_j in {+epsilon, -epsilon}, epsilon = 0.03$\ 单维改动人眼难辨\ 正负项互相随机抵消\ 标准差 $epsilon norm(w)_2 approx 0.10$]],
    bg: white, c: safe)

  unit(draw, (3.50, 2.55), (6.50, 5.00),
    align(center)[#small[*FGSM 梯度对齐微扰*]\
      #tiny[$delta = -epsilon dot "sign"(nabla_x cal(L))$\ 单维同样仅改 $0.03$\ $4096$ 维同向相干累加\ 偏移 $-epsilon norm(w)_1 = -6.144$]],
    bg: warn.lighten(92%), c: warn)

  line((1.75, 2.55), (1.75, 1.92), stroke: 0.8pt + safe, mark: arrow(safe))
  line((5.00, 2.55), (5.00, 1.92), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.25, 0.28), (3.25, 1.90),
    align(center)[#small(text(fill: safe)[*预测保持稳健*])\
      #tiny[$z_"rand" approx +3.01 > 0$\ 未跨过决策超平面]],
    bg: safe.lighten(92%), c: safe)

  unit(draw, (3.50, 0.28), (6.50, 1.90),
    align(center)[#small(text(fill: warn)[*高置信度误判翻转*])\
      #tiny[$z_"adv" = -3.144 < 0$\ 负类置信度跃至 $95.9%$]],
    bg: warn.lighten(90%), c: warn, w: 0.9pt)

  // 右半区 7.15..14.05 后训练表层对齐与四类越狱投毒绕过
  rect((7.15, 0), (14.05, 7.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.60, 7.28), anchor: "center", text(fill: warn)[*表层偏好对齐局限与越狱及投毒绕过*])

  let jb = (
    (7.38, 10.48, 5.30, 6.90, [*GCG 白盒梯度后缀*], [离散词元贪心坐标搜索\ 强制抬高肯定前缀似然]),
    (10.72, 13.82, 5.30, 6.90, [*分布外编码与角色*], [Base64 或罕见语种包装\ 避开对齐高频训练分布]),
    (7.38, 10.48, 3.45, 5.05, [*下游微调拆解对齐*], [几十条样本微调更新权重\ 即可擦除表层拒答抑制]),
    (10.72, 13.82, 3.45, 5.05, [*休眠后门数据投毒*], [混入极少带触发词脏样本\ 平时正常遇触发词激活]),
  )
  for (x1, x2, y1, y2, t, d) in jb {
    unit(draw, (x1, y1), (x2, y2),
      align(center)[#text(fill: warn)[#small(t)] \ #tiny(d)],
      bg: white, c: warn)
  }

  line((8.93, 3.45), (8.93, 2.86), stroke: 0.85pt + warn, mark: arrow(warn))
  line((12.27, 3.45), (12.27, 2.86), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.38, 1.72), (13.82, 2.84),
    align(center)[#small(text(fill: gold.darken(15%))[*后训练安全对齐表层（SFT 与 RLHF 概率拒答面）*])\
      #tiny[仅在常见提问分布上压低有害续写条件概率，未抹除底层参数知识]],
    bg: gold.lighten(88%), c: gold, w: 0.85pt)

  line((10.60, 1.72), (10.60, 1.30), stroke: 0.9pt + warn, mark: arrow(warn))

  unit(draw, (7.38, 0.28), (13.82, 1.28),
    align(center)[#small[*海量预训练基座参数知识库*]\
      #tiny[完整保留危险品合成、漏洞利用与攻击语料底层表征]],
    bg: accent.lighten(90%), c: accent)
})
