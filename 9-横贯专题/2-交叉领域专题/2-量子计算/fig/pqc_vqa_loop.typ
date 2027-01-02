// 参数化量子线路与 VQE / QAOA / VQC 经典-量子混合变分闭环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上层：QPU 浅层前向执行区
  rect((0, 3.55), (17.6, 7.35), radius: 0.14, fill: slate_bg, stroke: 0.8pt + blue)
  content((8.8, 6.95), anchor: "center", text(fill: blue)[QPU：浅层前向演化与散粒采样])

  boxnode(draw, (0.35, 4.05), (3.45, 6.42),
    small(text(fill: slate)[基态 $|0 chevron.r^(times.o n)$\ 输入特征 $x$]),
    bg: white, c: slate)

  line((3.45, 5.24), (4.05, 5.24), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (4.05, 4.05), (7.85, 6.42),
    small(text(fill: orange)[特征编码 $U_"enc"(x)$\ 角度：$O(1)$ 深\ 振幅：$Theta(2^n)$ 深]),
    bg: orange_bg, c: orange)

  line((7.85, 5.24), (8.45, 5.24), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (8.45, 4.05), (12.85, 6.42),
    small(text(fill: blue)[硬件高效拟设 $U_"var"(theta)$\ 可调 $R_y, R_z$ 旋转门\ 原生近邻 CNOT]),
    bg: blue_bg, c: blue)

  line((12.85, 5.24), (13.45, 5.24), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (13.45, 4.05), (17.25, 6.42),
    small(text(fill: green)[采样 $N_"shots"$ 次\ 期望 $chevron.l H chevron.r$\ 误差 $<= 1/sqrt(N)$]),
    bg: green_bg, c: green)

  // 右侧下行反馈箭头
  line((15.35, 3.55), (15.35, 2.55), stroke: 0.95pt + green, mark: arrow(green))
  content((13.35, 3.05), anchor: "center", small(text(fill: green)[回传期望 $hat(E)(x; theta)$]))

  // 下层：CPU/GPU 经典外环优化区
  rect((0, 0), (17.6, 2.55), radius: 0.14, fill: slate_bg, stroke: 0.8pt + accent)
  content((8.8, 2.18), anchor: "center", text(fill: accent)[CPU / GPU：代价评估与外环优化])

  boxnode(draw, (9.45, 0.35), (17.25, 1.82),
    small(text(fill: ink)[评估代价 $cal(L)(theta)$\ VQE 能量 / QAOA 组合 / VQC 分类]),
    bg: white, c: accent)

  line((9.45, 1.08), (8.65, 1.08), stroke: 0.9pt + accent, mark: arrow(accent))

  boxnode(draw, (0.35, 0.35), (8.65, 1.82),
    small(text(fill: purple)[参数移位梯度与优化器（SGD / Adam）\ 更新 $theta <- theta - eta nabla_theta cal(L)$]),
    bg: purple_bg, c: purple)

  // 左侧上行参数更新箭头
  line((4.65, 2.55), (4.65, 3.12), (10.65, 3.12), (10.65, 3.55), stroke: 0.95pt + purple, mark: arrow(purple))
  content((7.65, 2.86), anchor: "center", small(text(fill: purple)[下发新参数 $theta$]))
})
