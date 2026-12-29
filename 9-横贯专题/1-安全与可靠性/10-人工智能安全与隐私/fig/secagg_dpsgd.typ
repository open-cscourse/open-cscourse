// 联邦学习成对随机掩码安全聚合（SecAgg）与差分隐私随机梯度下降（DP-SGD）双层防线图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半区 0..6.70 第一道防线 密码学安全聚合 SecAgg
  rect((0, 0), (6.70, 7.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.35, 7.02), anchor: "center", text(fill: accent)[*第一道防线 成对掩码安全聚合（防单端反演）*])

  let cs = (
    (5.58, 6.58, [*客户端 1*], [$y_1 = (g_1 + r_(1,2) + r_(1,3)) mod M$]),
    (4.36, 5.36, [*客户端 2*], [$y_2 = (g_2 - r_(1,2) + r_(2,3)) mod M$]),
    (3.14, 4.14, [*客户端 3*], [$y_3 = (g_3 - r_(1,3) - r_(2,3)) mod M$]),
  )
  for (y1, y2, name, eq) in cs {
    unit(draw, (0.25, y1), (6.45, y2),
      align(center)[#small(text(fill: accent)[#name]) #h(4pt) #tiny(eq)],
      bg: white, c: accent)
  }

  content((3.35, 2.74), anchor: "center", tiny[成对经 Diffie-Hellman 协商种子派生伪随机掩码 $plus.minus r_(i,j)$])
  line((3.35, 2.48), (3.35, 1.98), stroke: 0.85pt + safe, mark: arrow(safe))

  unit(draw, (0.25, 0.25), (6.45, 1.96),
    align(center)[#small(text(fill: safe)[*聚合服务器仅见总和、单端零泄露*])\
      #tiny[任意单个 $y_i$ 与均匀随机噪声密码学不可区分\ 求和 $sum_i y_i mod M = (g_1 + g_2 + g_3) mod M$ 正负掩码精确相消]],
    bg: safe.lighten(90%), c: safe, w: 0.9pt)

  // 右半区 7.10..14.10 第二道防线 统计学差分隐私 DP-SGD
  rect((7.10, 0), (14.10, 7.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.60, 7.02), anchor: "center", text(fill: safe)[*第二道防线 差分隐私训练 DP-SGD（防模型记忆）*])

  unit(draw, (7.35, 5.48), (13.85, 6.62),
    align(center)[#small[*泊松子采样批次（$q = B \/ N$）独立反向传播*]\
      #tiny[保留每条样本各自的独立梯度向量 $g_1, g_2, dots, g_B$（严禁先求批均值）]],
    bg: white, c: ink)

  line((10.60, 5.48), (10.60, 5.02), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.35, 3.68), (13.85, 5.00),
    align(center)[#small[*算子一 逐样本 $ell_2$ 范数裁剪（界定个体敏感度）*]\
      #tiny[$tilde(g)_i = g_i \/ max(1, norm(g_i)_2 \/ C)$，强制单样本最大改动上界 $norm(tilde(g)_i)_2 <= C$]],
    new: true, w: 0.9pt)

  line((10.60, 3.68), (10.60, 3.22), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.35, 1.88), (13.85, 3.20),
    align(center)[#small[*算子二 求和注入校准高斯噪声并取批平均*]\
      #tiny[$hat(g) = frac(1, B)(sum_(i=1)^B tilde(g)_i + cal(N)(0, sigma^2 C^2 I_d))$，遮蔽单条样本在总和中的痕迹]],
    bg: gold.lighten(90%), c: gold, w: 0.9pt)

  line((10.60, 1.88), (10.60, 1.44), stroke: 0.85pt + safe, mark: arrow(safe))

  unit(draw, (7.35, 0.25), (13.85, 1.42),
    align(center)[#small(text(fill: safe)[*瑞利差分隐私（RDP）矩会计跟踪累计预算*])\
      #tiny[核算 $T$ 步迭代后最终模型满足 $(epsilon, delta)$-差分隐私，兼享后处理不变性]],
    bg: safe.lighten(90%), c: safe, w: 0.9pt)
})
