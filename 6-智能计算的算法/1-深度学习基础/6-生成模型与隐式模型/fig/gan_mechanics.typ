// 6.1.6 生成对抗网络双网络博弈回路与瓦瑟斯坦距离梯度对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm

  // 左框背景 (0 .. 7.45)
  rect((0, 0.12), (7.45, 5.75), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.72, 5.42), anchor: "center", [*双网络极小极大博弈与梯度回路*])

  unit(draw, (0.25, 1.45), (1.82, 2.50),
    align(center)[*先验噪声*\ #tiny[$z ~ cal(N)(0, I)$]],
    new: false)

  unit(draw, (2.28, 1.38), (4.32, 2.58),
    align(center)[#text(fill: accent)[*生成器 $G_theta$*]\ #tiny[伪造 $hat(x) = G_theta (z)$]],
    new: true, w: 0.9pt)

  unit(draw, (2.28, 3.60), (4.32, 4.75),
    align(center)[*真实数据集*\ #tiny[$x ~ p_("data")(x)$]],
    bg: ok_col.lighten(93%), c: ok_col)

  unit(draw, (4.82, 2.30), (7.22, 3.85),
    align(center)[#text(fill: warn)[*判别器 / 评论家*]\ #tiny[$D_phi (x)$ 或 $f_phi (x)$ \ 区分真伪或评估势差]],
    bg: warn.lighten(93%), c: warn, w: 0.9pt)

  line((1.82, 1.98), (2.28, 1.98), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.32, 1.98), (4.82, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.32, 4.18), (4.82, 3.40), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  // 反向梯度虚线回路
  line((6.02, 2.30), (6.02, 0.78), (3.30, 0.78), (3.30, 1.38),
    stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((4.45, 0.45), anchor: "center", tiny(text(fill: warn)[回传输入空间梯度 $nabla_(hat(x)) D_phi (hat(x))$ 驱动 $G_theta$ 更新]))

  // 右框背景 (7.75 .. 14.20)
  rect((7.75, 0.12), (14.20, 5.75), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(40%))
  content((10.97, 5.42), anchor: "center", [*流形无交集时的判别梯度对比*])

  // 坐标轴 (8.30, 1.75) -> x 到 13.75, y 到 4.78
  line((8.30, 1.75), (13.75, 1.75), stroke: 0.75pt + ink, mark: arrow(ink))
  line((8.30, 1.75), (8.30, 4.82), stroke: 0.75pt + ink, mark: arrow(ink))
  content((13.75, 1.48), anchor: "east", tiny[样本 $x$])
  content((8.45, 4.92), anchor: "west", tiny[判别输出 / 势函数值])

  // 伪造分布峰值在 x=9.25，真实分布峰值在 x=12.40
  line((9.25, 1.75), (9.25, 2.68), stroke: 1.6pt + accent)
  content((9.25, 1.48), anchor: "center", tiny(text(fill: accent)[伪造 $p_g$]))
  line((12.40, 1.75), (12.40, 2.68), stroke: 1.6pt + ok_col)
  content((12.40, 1.48), anchor: "center", tiny(text(fill: ok_col)[真实 $p_("data")$]))

  // 饱和 Sigmoid 判别器曲线
  bezier((8.50, 1.92), (10.25, 1.95), (9.10, 1.92), (9.80, 1.93), stroke: (paint: warn, thickness: 1.1pt, dash: "dashed"))
  bezier((10.25, 1.95), (11.55, 4.35), (10.82, 2.00), (11.02, 4.30), stroke: (paint: warn, thickness: 1.1pt, dash: "dashed"))
  bezier((11.55, 4.35), (13.45, 4.38), (12.15, 4.37), (12.95, 4.38), stroke: (paint: warn, thickness: 1.1pt, dash: "dashed"))
  content((12.25, 4.62), anchor: "center", tiny(text(fill: warn)[最优判别器 $D^star (x)$（两端饱和梯度趋零）]))

  // WGAN 1-Lipschitz 线性评论家斜线
  line((8.50, 2.10), (13.45, 4.15), stroke: 1.2pt + accent)
  content((10.80, 3.62), anchor: "east", tiny(text(fill: accent)[*1-Lipschitz 评论家*\ 恒定斜率 $|nabla f^star| = 1$]))

  unit(draw, (8.05, 0.25), (13.92, 1.15),
    align(center)[#tiny[WGAN-GP 施加梯度范数惩罚 $(||nabla f_phi||_2 - 1)^2$\ 彻底消除真伪流形分离区域的梯度消失]],
    new: true, w: 0.7pt)
})
