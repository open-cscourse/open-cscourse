// 6.1.6 生成对抗网络极小极大博弈、模式坍塌与瓦瑟斯坦梯度惩罚。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((4.4, 5.65), anchor: "center", [双网络极小极大博弈与模式坍塌])

  unit(draw, (0.1, 1.9), (2.3, 3.3),
    align(center)[先验噪声\ #tiny[$z ~ p(z)$]], bg: grey, c: ink)

  unit(draw, (2.85, 1.75), (5.65, 3.45),
    align(center)[生成器 $G_theta$\ #tiny[合成 $hat(x) = G_theta (z)$]], new: true)

  unit(draw, (2.85, 3.95), (5.65, 5.15),
    align(center)[真实分布\ #tiny[$x ~ p_("data")$]], bg: ok_col.lighten(93%), c: ok_col)

  unit(draw, (6.2, 2.55), (8.85, 4.35),
    align(center)[判别与评论\ #tiny[$D_phi$ 或 $f_phi$]], bg: bad.lighten(93%), c: bad)

  line((2.3, 2.6), (2.85, 2.6), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.65, 2.6), (6.2, 3.15), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.65, 4.55), (6.2, 3.85), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  line((7.52, 2.55), (7.52, 0.95), (4.25, 0.95), (4.25, 1.75),
    stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  content((4.45, 0.42), anchor: "center",
    tiny(text(fill: bad)[回传 $nabla_(hat(x)) D_phi$（扎堆单一局部簇即引发模式坍塌）]))

  line((9.35, 0.35), (9.35, 5.75), stroke: 0.6pt + ink.lighten(65%))

  content((13.5, 5.65), anchor: "center", [流形分离时的判别饱和与梯度惩罚])

  line((10.0, 1.55), (17.2, 1.55), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.0, 1.55), (10.0, 4.95), stroke: 0.75pt + ink, mark: arrow(ink))
  content((17.2, 1.88), anchor: "east", tiny[样本 $x$])

  line((11.3, 1.55), (11.3, 2.55), stroke: 1.6pt + accent)
  content((11.3, 1.22), anchor: "center", tiny(text(fill: accent)[伪造 $p_g$]))
  line((15.2, 1.55), (15.2, 2.55), stroke: 1.6pt + ok_col)
  content((15.2, 1.22), anchor: "center", tiny(text(fill: ok_col)[真实 $p_("data")$]))

  bezier((10.2, 1.75), (12.6, 1.78), (11.0, 1.75), (12.0, 1.76),
    stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  bezier((12.6, 1.78), (14.3, 4.45), (13.3, 1.82), (13.6, 4.40),
    stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  bezier((14.3, 4.45), (16.9, 4.48), (15.1, 4.47), (16.2, 4.48),
    stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  content((13.6, 4.82), anchor: "center",
    tiny(text(fill: bad)[最优判别器 $D^star (x)$ 两端饱和零梯度]))

  line((10.2, 1.95), (16.9, 4.25), stroke: 1.15pt + accent)
  content((13.7, 0.42), anchor: "center",
    tiny(text(fill: accent)[瓦瑟斯坦评论家施加梯度惩罚保持恒定斜率 $|nabla f_phi| approx 1$]))
})
