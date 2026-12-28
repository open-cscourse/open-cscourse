// 两层感知机的异或隐藏空间折叠变换与典型非线性激活函数导数特性对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 左半框：XOR 原始空间 -> 隐藏空间线性可分折叠
  rect((0, 0.58), (6.90, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.45, 5.42), anchor: "center", text(fill: accent)[*两层感知机把异或折叠为线性可分*])

  // 输入空间小坐标系 (0.35..3.05, 2.35..5.00)
  rect((0.28, 2.30), (3.18, 5.05), radius: 0.08, fill: white, stroke: 0.75pt + ink.lighten(25%))
  content((1.73, 4.82), anchor: "center", tiny[*输入空间 $(x_1, x_2)$*])
  line((0.75, 2.75), (2.75, 2.75), stroke: 0.7pt + ink, mark: arrow(ink))
  line((0.75, 2.75), (0.75, 4.45), stroke: 0.7pt + ink, mark: arrow(ink))
  content((2.88, 2.75), anchor: "west", tiny[$x_1$])
  content((0.75, 4.55), anchor: "south", tiny[$x_2$])
  // 四个 XOR 点：(0,0)->(0.95,2.95) 负，(1,1)->(2.35,4.15) 负，(1,0)->(2.35,2.95) 正，(0,1)->(0.95,4.15) 正
  circle((0.95, 2.95), radius: 0.11, fill: white, stroke: 1.0pt + ink)
  content((1.05, 2.60), anchor: "center", tiny[$(0,0)$])
  circle((2.35, 4.15), radius: 0.11, fill: white, stroke: 1.0pt + ink)
  content((2.35, 4.40), anchor: "center", tiny[$(1,1)$])
  circle((2.35, 2.95), radius: 0.11, fill: warn, stroke: 1.0pt + warn)
  content((2.35, 2.60), anchor: "center", tiny[$(1,0)$])
  circle((0.95, 4.15), radius: 0.11, fill: warn, stroke: 1.0pt + warn)
  content((1.22, 4.40), anchor: "center", tiny[$(0,1)$])

  line((3.24, 3.68), (3.66, 3.68), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.45, 4.02), anchor: "center", tiny[ReLU])

  // 隐藏空间小坐标系 (3.72..6.62, 2.30..5.05)
  // h1 = ReLU(x1 + x2 - 0), h2 = ReLU(x1 + x2 - 1) => (0,0)->(0,0); (1,0)&(0,1)->(1,0); (1,1)->(2,1)
  rect((3.72, 2.30), (6.62, 5.05), radius: 0.08, fill: white, stroke: 0.75pt + accent)
  content((5.17, 4.82), anchor: "center", tiny[*隐藏空间 $(h_1, h_2)$*])
  line((4.15, 2.75), (6.20, 2.75), stroke: 0.7pt + ink, mark: arrow(ink))
  line((4.15, 2.75), (4.15, 4.45), stroke: 0.7pt + ink, mark: arrow(ink))
  content((6.30, 2.75), anchor: "west", tiny[$h_1$])
  content((4.15, 4.55), anchor: "south", tiny[$h_2$])
  // 分界直线
  line((4.25, 3.18), (6.12, 4.02), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  // 折叠后的点：(0,0)->(4.32,2.92) 负；(1,0)&(0,1) 重合于 (1,0)->(5.12,2.92) 正；(1,1)->(2,1)->(5.92,3.95) 负
  circle((4.32, 2.92), radius: 0.11, fill: white, stroke: 1.0pt + ink)
  content((4.42, 2.58), anchor: "center", tiny[$(0,0)$])
  circle((5.12, 2.92), radius: 0.12, fill: warn, stroke: 1.0pt + warn)
  content((5.38, 2.58), anchor: "center", tiny[正类重合])
  circle((5.92, 3.95), radius: 0.11, fill: white, stroke: 1.0pt + ink)
  content((5.82, 4.22), anchor: "center", tiny[$(2,1)$])

  unit(draw, (0.28, 0.82), (6.62, 2.08),
    tiny[*隐藏层折叠变换公式*\ $h_1 = max(0, x_1 + x_2)$，$h_2 = max(0, x_1 + x_2 - 1)$\ 两个正类同映至 $(1,0)$，输出层 $y = h_1 - 2 h_2$ 一刀切开],
    bg: white, c: accent, w: 0.75pt)

  // 右半框：四类激活函数梯度与门控对比
  let rx = 7.12
  rect((rx, 0.58), (W, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((rx + 3.42, 5.42), anchor: "center", [*主流非线性激活函数的导数与演化*])

  unit(draw, (rx + 0.26, 4.02), (W - 0.26, 5.10),
    tiny[*Sigmoid 与 Tanh（早期有界平滑）*\ 两端 $|z|$ 较大时导数趋近 $0$ 引发梯度饱和\ Sigmoid 输出恒正（非零中心）导致更新呈之字形],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (rx + 0.26, 2.46), (W - 0.26, 3.82),
    tiny[*ReLU $max(0, z)$（分段线性稀疏）*\ 正半轴导数恒为 $1$，计算极简且彻底消除正端饱和\ 负半轴硬截断为 $0$，全批落入负区会引发神经元永久失活],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (rx + 0.26, 0.82), (W - 0.26, 2.26),
    tiny[*GELU 与门控激活 SwiGLU（现代深度模型主力）*\ GELU $z Phi(z)$ 在零点附近平滑过渡并保留微弱负梯度\ SwiGLU $(x W) dot.o "SiLU"(x V)$ 以乘法门筛选通道],
    new: true, w: 0.8pt)

  content((W / 2, 0.18), anchor: "center",
    small[非线性激活打破多层矩阵连乘的线性坍缩，把输入流形逐层折叠拉伸为顶层超平面易于切分的特征表示])
})
