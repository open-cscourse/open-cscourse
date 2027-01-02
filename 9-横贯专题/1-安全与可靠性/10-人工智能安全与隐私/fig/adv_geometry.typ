// 高维对抗样本几何机理：随机微扰抵消 vs FGSM/PGD 梯度相干累加
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：高维无穷范数球与决策超平面几何
  rect((0.0, 0.0), (9.2, 6.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.6, 6.35), anchor: "center", [高维 $ell_oo$ 扰动球与决策边界穿越])

  // 决策超平面 w^T x + b = 0
  line((6.1, 0.6), (3.8, 5.7), stroke: 1.2pt + ink)
  content((2.1, 5.45), anchor: "center", tiny(text(fill: green)[正类区 $z > 0$]))
  content((7.4, 5.45), anchor: "center", tiny(text(fill: redc)[负类区 $z < 0$]))
  content((5.85, 0.95), anchor: "west", tiny[超平面 $w^top x + b = 0$])

  // 无穷范数超立方体球 ||delta||_inf <= eps
  rect((1.7, 1.8), (4.5, 4.4), radius: 0.04, fill: blue_bg, stroke: (paint: blue, thickness: 0.8pt, dash: "dashed"))
  content((3.1, 1.4), anchor: "center", tiny(text(fill: blue)[$ell_oo$ 球 $norm(delta)_oo <= epsilon$]))

  // 干净点 x
  circle((3.1, 3.1), radius: 0.12, fill: blue, stroke: none)
  content((2.45, 3.15), anchor: "east", tiny(text(fill: blue)[$x$]))

  // 随机微扰箭头（留在正类区）
  line((3.1, 3.1), (3.6, 3.65), stroke: 1.0pt + green, mark: arrow(green))
  content((2.65, 4.02), anchor: "center", tiny(text(fill: green)[随机 $delta_"rand"$]))

  // FGSM/PGD 沿梯度符号微扰（直指超立方体角点，越界进入负类）
  line((3.1, 3.1), (4.45, 2.05), stroke: 1.1pt + orange, mark: arrow(orange))
  content((4.45, 2.42), anchor: "west", tiny(text(fill: orange)[PGD 多步投影]))

  // 放大到决策得分空间：等效偏移跨越超平面
  line((4.45, 2.05), (6.9, 2.9), stroke: 1.15pt + redc, mark: arrow(redc))
  circle((6.9, 2.9), radius: 0.12, fill: redc, stroke: none)
  content((7.1, 3.35), anchor: "center", tiny(text(fill: redc)[$x_"adv"$ 高置信误判]))

  // 右面板：d = 4096 维内积偏移定量对比
  rect((9.6, 0.0), (17.6, 6.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.6, 6.35), anchor: "center", [维度放大效应（$d = 4096, epsilon = 0.03$）])

  boxnode(draw, (10.1, 4.15), (17.1, 5.75),
    small(text(fill: green)[随机符号微扰：正负抵消\ $"Std"(Delta z) = epsilon norm(w)_2 prop sqrt(d)$\ 得分波动 $plus.minus 0.10$，仍为正类]),
    bg: green_bg, c: green)

  boxnode(draw, (10.1, 2.15), (17.1, 3.75),
    small(text(fill: redc)[FGSM 梯度对齐：全维同向累加\ $Delta z = -epsilon norm(w)_1 prop d$\ 偏移 $-6.144$，自信翻转为负类]),
    bg: red_bg, c: redc)

  boxnode(draw, (10.1, 0.45), (17.1, 1.75),
    tiny(text(fill: ink)[放大倍率 $norm(w)_1 / norm(w)_2 approx sqrt(d) = 64$\ 迭代 PGD 在非线性曲面沿梯度步步逼近]),
    bg: white, c: slate)
})
