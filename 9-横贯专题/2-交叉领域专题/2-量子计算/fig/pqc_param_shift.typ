// 9.2.2 经典-量子混合变分神经网络闭环与参数移位求导法则示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 量子处理单元（QPU）浅层参数化量子线路 PQC
  rect((0.0, 2.48), (14.0, 5.75), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((7.0, 5.45), small(text(fill: accent)[*量子处理单元（QPU）上的参数化量子线路（PQC / 量子神经网络前向采样）*]))

  // 左侧经典输入向量
  unit(draw, (0.25, 2.95), (2.22, 5.05), bg: white, c: ink,
    [#tiny[*经典特征输入*\
     $bold(x) = (x_0, x_1, dots)$\
     #v(3pt)
     角度编码 $O(1)$ 深\
     振幅编码 $2^n$ 维\
     制备深达 $O(2^n)$]])

  // 三条量子比特线
  let qy = (4.65, 4.02, 3.39)
  for i in range(3) {
    content((2.62, qy.at(i)), tiny[$|0 chevron.r$])
    line((2.92, qy.at(i)), (9.74, qy.at(i)), stroke: 0.8pt + ink)
  }
  line((2.24, 4.02), (2.46, 4.02), stroke: 0.85pt + ink, mark: arr(ink))

  // 1. 特征编码层 U_enc(x)
  rect((3.10, 2.72), (4.82, 5.12), radius: 0.08, fill: white, stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  content((3.96, 2.92), tiny(text(fill: accent)[编码层 $U_("enc")(bold(x))$]))
  for i in range(3) {
    unit(draw, (3.38, qy.at(i) - 0.21), (4.54, qy.at(i) + 0.21), new: true, r: 0.05, tiny[$R_y (x_#i)$])
  }

  // 2. 可训练变分纠缠拟设 U_var(theta)
  rect((5.10, 2.72), (9.48, 5.12), radius: 0.08, fill: white, stroke: (paint: purple, thickness: 0.7pt, dash: "dashed"))
  content((7.29, 2.92), tiny(text(fill: purple)[变分纠缠拟设 $U_("var")(bold(theta))$（旋转加近邻纠缠）]))
  for i in range(3) {
    unit(draw, (5.35, qy.at(i) - 0.21), (6.49, qy.at(i) + 0.21), bg: purple.lighten(91%), c: purple, r: 0.05, tiny[$R_y (theta_#i)$])
    unit(draw, (6.69, qy.at(i) - 0.21), (7.83, qy.at(i) + 0.21), bg: purple.lighten(91%), c: purple, r: 0.05, tiny[$R_z (phi_#i)$])
  }
  circle((8.38, qy.at(0)), radius: 0.08, fill: purple, stroke: none)
  line((8.38, qy.at(0)), (8.38, qy.at(1) - 0.15), stroke: 0.85pt + purple)
  circle((8.38, qy.at(1)), radius: 0.15, fill: none, stroke: 0.85pt + purple)
  line((8.23, qy.at(1)), (8.53, qy.at(1)), stroke: 0.85pt + purple)

  circle((8.95, qy.at(1)), radius: 0.08, fill: purple, stroke: none)
  line((8.95, qy.at(1)), (8.95, qy.at(2) - 0.15), stroke: 0.85pt + purple)
  circle((8.95, qy.at(2)), radius: 0.15, fill: none, stroke: 0.85pt + purple)
  line((8.80, qy.at(2)), (9.10, qy.at(2)), stroke: 0.85pt + purple)

  // 3. 泡利可观测量读出与散粒采样
  unit(draw, (9.75, 2.95), (13.75, 5.05), bg: white, c: ok,
    [#tiny[*泡利可观测量采样读出*\
     重复运行测量 $N_("shots")$ 次\
     估计期望值 $hat(E)(bold(theta)) approx chevron.l H chevron.r$\
     #v(2pt)
     散粒统计误差（Shot Noise）\
     $sigma_("shot") = O(1 / sqrt(N_("shots")))$]])

  // 下半部 经典 CPU / GPU 主机端 参数移位求导与优化器闭环
  rect((0.0, 0.0), (14.0, 2.04), radius: 0.12, fill: lightbg, stroke: 0.75pt + ink.lighten(35%))
  content((7.0, 1.76), small[*经典 CPU / GPU 主机端精确梯度求解与参数更新（无需保存或测量中间叠加态）*])

  unit(draw, (0.22, 0.20), (4.48, 1.48), bg: warn.lighten(94%), c: warn,
    [#tiny[*为何无法照搬 7.2.2 反向传播*\
     不可克隆且观测中间态即坍缩，\
     硬件无法缓存前向中间量子态]])

  unit(draw, (4.76, 0.20), (10.14, 1.48), bg: white, c: purple,
    [#tiny[*参数移位求导法则（Parameter-Shift Rule）*\
     对第 $k$ 个参数正负平移 $pi / 2$ 各前向采样一次\
     $frac(partial chevron.l H chevron.r, partial theta_k) = frac(1, 2) [chevron.l H chevron.r (theta_k + frac(pi, 2)) - chevron.l H chevron.r (theta_k - frac(pi, 2))]$]])

  unit(draw, (10.42, 0.20), (13.78, 1.48), bg: ok.lighten(92%), c: ok,
    [#tiny[*经典优化器（SGD / Adam）*\
     $bold(theta) arrow.l bold(theta) - eta nabla_(bold(theta)) cal(L)$\
     共需 $2 P$ 组移位电路采样]])

  // 上下闭环箭头
  line((11.75, 2.93), (11.75, 2.08), stroke: 1.0pt + ok, mark: arr(ok))
  content((12.75, 2.26), tiny(text(fill: ok)[上传期望值估计]))
  line((4.50, 0.84), (4.74, 0.84), stroke: 0.9pt + ink, mark: arr(ink))
  line((10.16, 0.84), (10.40, 0.84), stroke: 0.9pt + ink, mark: arr(ink))
  line((7.30, 2.06), (7.30, 2.70), stroke: 1.0pt + purple, mark: arr(purple))
  content((5.85, 2.26), tiny(text(fill: purple)[下发移位与更新参数]))
})
