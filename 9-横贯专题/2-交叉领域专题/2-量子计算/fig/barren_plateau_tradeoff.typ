// 贫瘠高原梯度方差指数衰减与表达力-可训练性权衡
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：半对数梯度方差衰减图
  rect((0, 0), (9.5, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.75, 7.08), anchor: "center", text(fill: blue)[梯度方差衰减与散粒底板])

  rect((0.35, 0.35), (9.15, 6.68), radius: 0.1, fill: white, stroke: 0.7pt + border)

  // 底部散粒噪声底板带
  rect((1.25, 1.15), (8.75, 2.45), fill: red_bg, stroke: none)
  line((1.25, 2.45), (8.75, 2.45), stroke: (paint: redc, thickness: 0.8pt, dash: "dashed"))
  content((5.0, 1.78), anchor: "center", tiny(text(fill: redc)[散粒噪声底板 $1/N_"shots"$（不可训练区）]))

  // 坐标轴
  line((1.25, 1.15), (8.85, 1.15), stroke: 0.75pt + slate, mark: arrow(slate))
  line((1.25, 1.15), (1.25, 6.32), stroke: 0.75pt + slate, mark: arrow(slate))
  content((8.25, 0.78), anchor: "center", tiny[比特数 $n$])
  content((2.65, 6.18), anchor: "center", tiny[$log_10 "Var"[partial_k C]$])

  // 绿色曲线：浅层局部 / 等变拟设 Omega(1/poly(n))
  line((1.65, 5.65), (3.1, 5.15), (5.0, 4.72), (7.0, 4.42), (8.55, 4.22), stroke: 1.2pt + green)
  circle((1.65, 5.65), radius: 0.08, fill: green, stroke: green)
  circle((5.0, 4.72), radius: 0.08, fill: green, stroke: green)
  circle((8.55, 4.22), radius: 0.08, fill: green, stroke: green)
  content((6.55, 5.38), anchor: "center", tiny(text(fill: green)[浅层局部 / 对称拟设\ $Omega(1/"poly"(n))$]))

  // 红色曲线：深层随机 / 全局损失 / 噪声 O(2^-n)
  line((1.65, 5.65), (2.75, 4.6), (3.95, 3.55), (5.45, 2.45), (7.5, 1.32), stroke: 1.2pt + redc)
  circle((1.65, 5.65), radius: 0.08, fill: redc, stroke: redc)
  circle((2.75, 4.6), radius: 0.08, fill: redc, stroke: redc)
  circle((3.95, 3.55), radius: 0.08, fill: redc, stroke: redc)
  content((3.15, 3.12), anchor: "center", tiny(text(fill: redc)[$O(2^(-n))$ 坍塌]))

  // 横轴刻度
  content((1.65, 0.78), anchor: "center", tiny[2])
  content((2.75, 0.78), anchor: "center", tiny[4])
  content((3.95, 0.78), anchor: "center", tiny[6])
  content((6.15, 0.78), anchor: "center", tiny[30])

  // 右面板：表达力-可训练性-经典可模拟三难权衡
  rect((9.9, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.75, 7.08), anchor: "center", text(fill: accent)[表达力与可训练性权衡])

  boxnode(draw, (10.25, 4.95), (17.25, 6.62),
    small(text(fill: redc)[无结构强表达（酉 2-设计）\ 测度集中陷贫瘠高原，需 $Omega(2^n)$ 采样]),
    bg: red_bg, c: redc)

  boxnode(draw, (10.25, 2.65), (17.25, 4.52),
    small(text(fill: green)[对称航道（QCNN / 等变拟设）\ 局部损失加 $O(log n)$ 深度兼顾训练]),
    bg: green_bg, c: green)

  boxnode(draw, (10.25, 0.35), (17.25, 2.22),
    small(text(fill: orange)[过度受限极窄子空间\ 免于贫瘠高原，但易被经典模拟]),
    bg: orange_bg, c: orange)
})
