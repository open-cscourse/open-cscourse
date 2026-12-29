#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：损失尖峰与稳定收敛轨迹
  let ox = 0.90
  let oy = 1.35
  line((ox, oy), (5.00, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.15), stroke: 0.85pt + ink, mark: arrow(ink))
  content((2.95, 0.70), anchor: "center", sm[训练迭代步数])
  content((0.35, 3.30), anchor: "center", sm[损失])

  line((1.10, 4.65), (1.85, 3.55), (2.40, 3.15), (2.70, 4.95), (3.05, 4.15), (4.65, 4.25),
    stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
  content((3.70, 5.15), anchor: "center", sm(text(fill: bad)[损失尖峰发散]))

  line((1.10, 4.65), (1.85, 3.55), (2.65, 2.95), (3.65, 2.50), (4.75, 2.20),
    stroke: 1.3pt + blue_s)
  content((3.75, 1.95), anchor: "center", sm(text(fill: blue_s)[稳定收敛轨迹]))

  // 右区上路：注意力对数几率防护
  card(draw, (5.55, 3.45), (9.35, 5.10),
    [深层注意力投影\ 权重范数持续放大],
    bg: org_f, st: org_s)
  line((9.40, 4.27), (9.95, 4.27), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  card(draw, (10.00, 3.45), (13.80, 5.10),
    [逐头均方根 QK-Norm\ 内积严格小于 $sqrt(d_h)$],
    bg: blue_f, st: blue_s)
  line((13.85, 4.27), (14.40, 4.27), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  card(draw, (14.45, 3.45), (17.95, 5.10),
    [消除单点饱和\ 注意力梯度平滑],
    bg: grn_f, st: grn_s)

  // 右区下路：输出层配分函数防护
  card(draw, (5.55, 1.05), (9.35, 2.70),
    [词表输出对数几率\ 正向漂移致指数上溢],
    bg: org_f, st: org_s)
  line((9.40, 1.87), (9.95, 1.87), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  card(draw, (10.00, 1.05), (13.80, 2.70),
    [叠加 z-loss 正则\ $+ lambda_z (log Z)^2$],
    bg: blue_f, st: blue_s)
  line((13.85, 1.87), (14.40, 1.87), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  card(draw, (14.45, 1.05), (17.95, 2.70),
    [锚定配分函数\ 保持类别概率比],
    bg: grn_f, st: grn_s)
})
