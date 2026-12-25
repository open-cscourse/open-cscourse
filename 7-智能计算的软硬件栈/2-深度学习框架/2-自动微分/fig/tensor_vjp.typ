// 常用张量算子的向量雅可比乘积（VJP）规则示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.45
  let gap = 0.42
  let W = 3 * cw + 2 * gap  // 14.19 cm

  // 列 1：矩阵乘法 VJP
  let x1 = 0
  rect((x1, 0.55), (x1 + cw, 5.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x1 + cw / 2, 4.95), anchor: "center", text(fill: accent)[*矩阵乘法（形状严格对齐）*])
  unit(draw, (x1 + 0.3, 3.65), (x1 + cw - 0.3, 4.55),
    tiny[*前向运算*\ $C = A B$\ $(M times K) times (K times N) -> (M times N)$], new: false, w: 0.7pt)
  line((x1 + cw / 2, 3.65), (x1 + cw / 2, 3.15), stroke: 0.85pt + warn, mark: arrow(warn))
  content((x1 + cw / 2 + 0.12, 3.40), anchor: "west", tiny(text(fill: warn)[传入上游 $overline(C)$]))
  unit(draw, (x1 + 0.3, 1.80), (x1 + cw - 0.3, 3.12),
    tiny[*反向 VJP 规则*\ $overline(A) = overline(C) B^top$（形状 $M times K$）\ $overline(B) = A^top overline(C)$（形状 $K times N$）],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)
  content((x1 + cw / 2, 1.15), anchor: "center", align(center, tiny[无需显式构造四维雅可比张量\ 直接复用矩阵乘法核函数]))

  // 列 2：广播的反向归约
  let x2 = cw + gap
  rect((x2, 0.55), (x2 + cw, 5.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x2 + cw / 2, 4.95), anchor: "center", text(fill: accent)[*广播前向扇出与反向求和*])
  unit(draw, (x2 + 0.3, 3.65), (x2 + cw - 0.3, 4.55),
    tiny[*前向零拷贝广播*\ 偏置 $b$（$1 times H$）复用至 $B$ 行\ 加到线性输出（$B times H$）], new: false, w: 0.7pt)
  line((x2 + cw / 2, 3.65), (x2 + cw / 2, 3.15), stroke: 0.85pt + warn, mark: arrow(warn))
  content((x2 + cw / 2 + 0.12, 3.40), anchor: "west", tiny(text(fill: warn)[多路径求和]))
  unit(draw, (x2 + 0.3, 1.80), (x2 + cw - 0.3, 3.12),
    tiny[*反向 VJP 规则*\ 沿批维度（第 0 维）求和归约\ $overline(b)_j = sum_(i=0)^(B-1) overline(Y)_(i,j)$（形状 $1 times H$）],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)
  content((x2 + cw / 2, 1.15), anchor: "center", align(center, tiny[广播本质是单元素馈送多路径\ 反向按加法法则沿广播轴求和]))

  // 列 3：稳定 Softmax 交叉熵
  let x3 = 2 * (cw + gap)
  rect((x3, 0.55), (x3 + cw, 5.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x3 + cw / 2, 4.95), anchor: "center", text(fill: accent)[*稳定 Softmax 交叉熵联合反向*])
  unit(draw, (x3 + 0.3, 3.65), (x3 + cw - 0.3, 4.55),
    tiny[*前向最大值平移*\ $tilde(z)_i = z_i - max_j z_j <= 0$\ 避免 $exp(z_i)$ 上溢或下溢], new: false, w: 0.7pt)
  line((x3 + cw / 2, 3.65), (x3 + cw / 2, 3.15), stroke: 0.85pt + warn, mark: arrow(warn))
  content((x3 + cw / 2 + 0.12, 3.40), anchor: "west", tiny(text(fill: warn)[联合化简]))
  unit(draw, (x3 + 0.3, 1.80), (x3 + cw - 0.3, 3.12),
    tiny[*融合反向梯度*\ $(partial L)/(partial z_i) = p_i - y_i$\ 预测概率减去真实独热标签],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)
  content((x3 + cw / 2, 1.15), anchor: "center", align(center, tiny[绕开逐算子拆解的除法不稳定\ 既省中间缓存又保数值稳定]))

  content((W / 2, 0.15), anchor: "center",
    small[框架直接在张量粒度定义局部 VJP 规则，避免将高维张量拆散为海量标量节点或显式存储雅可比矩阵])
})
