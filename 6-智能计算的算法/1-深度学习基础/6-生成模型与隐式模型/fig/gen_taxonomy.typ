// 6.1.6 四大深度生成建模范式的概率机制与特性对比版图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.24
  let gap = 0.42
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.55), (W, 6.32),
    align(center)[*深度生成建模核心目标* #h(6pt) #small[从经验样本学习高维分布 $p_theta (x) approx p_("data")(x)$ 并采样高保真多样新样本]],
    bg: grey, c: ink, w: 0.8pt)

  unit(draw, (0, 4.68), (2 * bw + gap, 5.32),
    align(center)[#tiny[*显式似然驱动家族*（直接计算或下界逼近对数似然 $ln p_theta (x)$）]],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)

  unit(draw, (2 * (bw + gap), 4.68), (W, 5.32),
    align(center)[#tiny[*隐式采样与向量场传输家族*（绕开配分函数直接变换先验噪声）]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  let cards = (
    (0 * (bw + gap), accent, [*自回归生成模型*],
      [$p_theta (x) = product_i p_theta (x_i | x_(<i))$],
      [精确链式对数似然 \ 交叉熵单步并行训练 \ 逐词元串行解码采样 \ 模式覆盖全、适合离散]),
    (1 * (bw + gap), accent, [*变分自编码器 VAE*],
      [$ln p_theta (x) >= cal(L)_("ELBO")$],
      [引入编码器 $q_phi (z | x)$ \ 重构似然减先验散度 \ 潜空间一步前向解码 \ 训练稳定但易偏平滑]),
    (2 * (bw + gap), warn, [*生成对抗网络 GAN*],
      [$min_G max_D V(D, G)$],
      [生成器与判别器博弈 \ 无显式密度一步采样 \ 细节锐利、推理极快 \ 易发饱和与模式坍塌]),
    (3 * (bw + gap), ok_col, [*扩散与流匹配模型*],
      [$x_0 <-> x_t <-> z ~ cal(N)(0, I)$],
      [多步加噪与去噪回归 \ 噪声预测或直线流场 \ 数步至数十步迭代采样 \ 兼顾高保真与全模式]),
  )

  for (x, col, title, eq, desc) in cards {
    rect((x, 1.32), (x + bw, 4.45), radius: 0.10, fill: col.lighten(95%), stroke: 0.85pt + col)
    content((x + bw / 2, 4.08), anchor: "center", text(fill: col)[#title])
    content((x + bw / 2, 3.55), anchor: "center", tiny[#eq])
    line((x + 0.32, 3.22), (x + bw - 0.32, 3.22), stroke: 0.5pt + col.lighten(40%))
    content((x + bw / 2, 2.25), anchor: "center", align(center, tiny[#desc]))
  }

  unit(draw, (0, 0.10), (W, 1.08),
    align(center)[#tiny[*生成模型三难权衡（Trilemma）演进规律*\ 早期模型难以同时兼顾快速采样、高样本细节质量与完整多峰模式覆盖，现代潜空间流匹配与少步蒸馏正逐步弥合三者鸿沟]],
    new: false, w: 0.75pt)
})
