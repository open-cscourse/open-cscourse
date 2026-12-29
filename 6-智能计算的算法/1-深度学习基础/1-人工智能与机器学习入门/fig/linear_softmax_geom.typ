// 6.1.1 线性模型加多分类 Softmax 超平面切分与交叉熵最大似然几何意义。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：二维特征空间超平面切分 (0 .. 7.8, 0 .. 6.8)
  rect((0, 0), (7.8, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((3.9, 6.38), anchor: "center", [*特征空间的线性超平面切分*])

  // 坐标轴
  line((0.8, 1.2), (7.0, 1.2), stroke: 0.75pt + ink.lighten(25%), mark: arrow(ink))
  line((1.1, 0.9), (1.1, 5.8), stroke: 0.75pt + ink.lighten(25%), mark: arrow(ink))
  content((7.15, 1.2), anchor: "west", tiny[$x_1$])
  content((1.1, 5.95), anchor: "south", tiny[$x_2$])

  // 三分类交点 (3.85, 3.30) 向外发射三条判别射线
  let cx = 3.85
  let cy = 3.30
  line((cx, cy), (3.85, 5.75), stroke: 1.05pt + accent)
  line((cx, cy), (1.40, 1.75), stroke: 1.05pt + accent)
  line((cx, cy), (6.55, 2.05), stroke: 1.05pt + accent)
  circle((cx, cy), radius: 0.07, fill: ink, stroke: none)

  // 三类样本散点与区域标记
  for p in ((2.0, 4.7), (2.6, 5.1), (2.2, 3.8), (3.0, 4.4), (1.8, 3.1)) {
    circle(p, radius: 0.08, fill: accent, stroke: none)
  }
  content((2.35, 5.55), anchor: "center", tiny(text(fill: accent)[类别 0 域]))

  for p in ((5.1, 4.8), (5.8, 4.3), (4.8, 3.9), (6.0, 3.3), (5.3, 5.3)) {
    circle(p, radius: 0.08, fill: okc, stroke: none)
  }
  content((5.55, 5.65), anchor: "center", tiny(text(fill: okc)[类别 1 域]))

  for p in ((3.3, 1.8), (4.1, 2.1), (4.7, 1.7), (2.7, 1.6), (3.8, 1.5)) {
    circle(p, radius: 0.08, fill: bad, stroke: none)
  }
  content((5.65, 1.55), anchor: "center", tiny(text(fill: bad)[类别 2 域]))

  content((3.9, 0.45), anchor: "center",
    tiny[分界面 $(w_c - w_k)^T x + b_c - b_k = 0$ 为平直超平面])

  // 右面板：Softmax 概率映射与交叉熵梯度 (8.4 .. 17.6, 0 .. 6.8)
  rect((8.4, 0), (17.6, 6.8), radius: 0.14, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((13.0, 6.38), anchor: "center", text(fill: accent)[*多分类概率映射与最大似然残差*])

  unit(draw, (8.80, 4.45), (12.75, 5.75),
    align(center)[*仿射得分向量*\ #tiny[$z = W^T x + b$]], new: true)
  unit(draw, (13.25, 4.45), (17.20, 5.75),
    align(center)[*减最大值归一化*\ #tiny[$p_c = exp(z_c - m) / Z$]], bg: white, c: accent)
  line((12.75, 5.10), (13.25, 5.10), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.80, 2.45), (12.75, 3.75),
    align(center)[*独热真实分布 $q$*\ #tiny[真实类 $q_y = 1$，余为 $0$]], bg: white)
  unit(draw, (13.25, 2.45), (17.20, 3.75),
    align(center)[*交叉熵负对数似然*\ #tiny[$ell_"CE" = -sum q_c ln p_c = -ln p_y$]],
    bg: bad.lighten(93%), c: bad)
  line((15.22, 4.45), (15.22, 3.75), stroke: 0.8pt + bad, mark: arrow(bad))
  line((12.75, 3.10), (13.25, 3.10), stroke: 0.8pt + bad, mark: arrow(bad))

  line((15.22, 2.45), (15.22, 1.85), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (8.80, 0.55), (17.20, 1.85),
    align(center)[*指数与对数抵消后的解析梯度：$partial ell_"CE" / partial z = p - q$*\
      #tiny[预测概率越偏离真实独热标签，反向修正拉力越大]],
    bg: okc.lighten(91%), c: okc)
})
