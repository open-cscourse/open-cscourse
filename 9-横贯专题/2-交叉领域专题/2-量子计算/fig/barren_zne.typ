// 9.2.2 贫瘠高原梯度方差指数衰减与门折叠零噪声外推（ZNE）示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左面板 贫瘠高原梯度方差指数衰减与散粒噪声底板
  rect((0.0, 0.0), (6.75, 5.65), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((3.37, 5.34), small[*贫瘠高原（Barren Plateaus）梯度方差指数衰减*])

  // 坐标图区 (半对数坐标示意)
  rect((0.24, 1.44), (6.52, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(40%))
  line((0.95, 1.96), (6.22, 1.96), stroke: 0.8pt + ink, mark: arr(ink))
  line((0.95, 1.96), (0.95, 4.72), stroke: 0.8pt + ink, mark: arr(ink))
  content((3.62, 1.66), tiny[量子比特数 $n$])
  content((1.95, 4.76), tiny[$log "Var"[partial_k C]$])

  // 散粒采样噪声底板阴影区
  rect((0.96, 1.97), (6.12, 2.78), fill: warn.lighten(88%), stroke: none)
  line((0.96, 2.78), (6.12, 2.78), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((3.58, 2.36), align(center, tiny(text(fill: warn)[散粒噪声底板 $sigma_("shot")^2 approx 1 / N_("shots")$\ 微弱真实梯度被统计波动掩盖])))

  // 曲线 1 浅层局部可观测量
  line((1.28, 4.38), (2.45, 4.24), (3.62, 4.10), (4.78, 3.98), (5.92, 3.86), stroke: 1.3pt + ok)
  for pt in ((1.28, 4.38), (2.45, 4.24), (3.62, 4.10), (4.78, 3.98), (5.92, 3.86)) {
    circle(pt, radius: 0.07, fill: ok, stroke: none)
  }
  content((4.42, 4.46), tiny(text(fill: ok)[浅层局部可观测量 $"Var" in Omega(1 / "poly"(n))$]))

  // 曲线 2 随机深层全局损失或噪声诱导贫瘠高原
  line((1.28, 4.24), (2.45, 3.66), (3.62, 3.08), (4.78, 2.50), (5.92, 2.06), stroke: 1.3pt + warn)
  for pt in ((1.28, 4.24), (2.45, 3.66), (3.62, 3.08), (4.78, 2.50), (5.92, 2.06)) {
    circle(pt, radius: 0.07, fill: warn, stroke: none)
  }
  content((4.55, 3.32), tiny(text(fill: warn)[深层全局或退极化噪声 $"Var" in O(2^(-n))$]))

  // 底部缓解策略总结框
  unit(draw, (0.24, 0.18), (6.52, 1.28), bg: white, c: ok,
    [#tiny[*缓解贫瘠高原的结构性对策*\
     采用单双比特局部泡利可观测量并限制深度 $L in O(log n)$，\
     结合贴合问题对称性的拟设与小角度近恒等分层初始化]])

  // 右面板 酉门折叠与理查森零噪声外推（ZNE）
  rect((7.05, 0.0), (14.0, 5.65), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((10.52, 5.34), small[*酉门折叠（Gate Folding）与零噪声外推（ZNE）*])

  // 上方 门折叠放大噪声示意
  rect((7.24, 3.88), (13.80, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + purple)
  content((8.25, 4.74), tiny[*原门*（$lambda=1$）])
  line((7.50, 4.26), (9.00, 4.26), stroke: 0.8pt + ink)
  unit(draw, (7.97, 4.04), (8.53, 4.48), new: true, r: 0.05, tiny[$U$])

  line((9.16, 4.26), (9.62, 4.26), stroke: 0.9pt + purple, mark: arr(purple))

  content((11.58, 4.74), tiny[*$3$ 倍门折叠*（$U U^dagger U = U$，$lambda=3$）])
  line((9.80, 4.26), (13.60, 4.26), stroke: 0.8pt + ink)
  unit(draw, (10.10, 4.04), (10.70, 4.48), new: true, r: 0.05, tiny[$U$])
  unit(draw, (11.35, 4.04), (12.05, 4.48), bg: purple.lighten(90%), c: purple, r: 0.05, tiny[$U^dagger$])
  unit(draw, (12.68, 4.04), (13.28, 4.48), new: true, r: 0.05, tiny[$U$])

  // 中部 理查森外推曲线图
  rect((7.24, 1.44), (13.80, 3.70), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(40%))
  line((8.20, 2.02), (13.45, 2.02), stroke: 0.8pt + ink, mark: arr(ink))
  line((8.48, 1.90), (8.48, 3.52), stroke: 0.8pt + ink, mark: arr(ink))
  content((11.05, 1.58), tiny[噪声缩放倍数 $lambda$])
  content((7.82, 3.32), tiny[$chevron.l Z chevron.r (lambda)$])

  for item in ((8.48, "0"), (9.38, "1"), (11.18, "3"), (12.98, "5")) {
    line((item.at(0), 1.97), (item.at(0), 2.07), stroke: 0.7pt + ink)
    content((item.at(0), 1.82), tiny[#item.at(1)])
  }

  line((8.48, 3.28), (9.38, 3.04), stroke: (paint: ok, thickness: 1.2pt, dash: "dashed"))
  line((9.38, 3.04), (11.18, 2.62), (12.98, 2.28), stroke: 1.2pt + accent)
  circle((8.48, 3.28), radius: 0.10, fill: ok, stroke: 0.7pt + white)
  for pt in ((9.38, 3.04), (11.18, 2.62), (12.98, 2.28)) {
    circle(pt, radius: 0.08, fill: warn, stroke: none)
    line((pt.at(0), pt.at(1) - 0.15), (pt.at(0), pt.at(1) + 0.15), stroke: 0.65pt + warn)
  }
  content((10.12, 3.36), tiny(text(fill: ok)[理查森外推点 $lambda -> 0$]))
  content((12.00, 2.98), tiny(text(fill: warn)[含噪实测点 $(1 times, 3 times, 5 times)$]))

  // 底部物理代价边界框
  unit(draw, (7.24, 0.18), (13.80, 1.28), bg: warn.lighten(94%), c: warn,
    [#tiny[*量子误差缓解（QEM）的免冗余优势与根本物理边界*\
     免额外物理比特即可消除低阶偏差，但组合权重令采样方差\
     放大 $sum_i w_i^2 > 1$ 且随深度指数增长，难替代容错纠错]])
})
