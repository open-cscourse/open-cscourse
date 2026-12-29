// 6.1.5 图卷积双侧度归一化拉普拉斯平滑与深层过平滑退化边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左半幅 双侧度归一化与低通平滑机理 (0 .. 7.55)
  rect((0, 0.15), (7.55, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + accent)
  content((3.78, 7.20), anchor: "center", small(text(fill: accent)[*双侧度归一化与低通平滑*]))

  let phub = (1.65, 5.45)
  let pleaf = (5.85, 5.45)
  line(phub, pleaf, stroke: 1.3pt + accent)
  content((3.75, 5.95), anchor: "center", tiny(text(fill: accent)[$hat(A)_(i j) = 1 / sqrt(tilde(d)_i tilde(d)_j)$]))

  circle(phub, radius: 0.65, fill: bad.lighten(88%), stroke: 0.95pt + bad)
  content(phub, anchor: "center", align(center)[#tiny[*枢纽 $v_i$*]\ #tiny[$tilde(d)_i = 100$]])

  circle(pleaf, radius: 0.58, fill: okc.lighten(88%), stroke: 0.95pt + okc)
  content(pleaf, anchor: "center", align(center)[#tiny[*边缘 $v_j$*]\ #tiny[$tilde(d)_j = 2$]])

  box-node(draw, (0.35, 2.35), (7.20, 4.15),
    align(center)[#small[$H^((l+1)) = sigma(tilde(D)^(-1/2) tilde(A) tilde(D)^(-1/2) H^((l)) W^((l)))$]\ #v(2pt)
      #tiny[自环保留自身特征，双侧度缩放抑制幅值失衡]],
    hi: true, w: 0.8pt)

  box-node(draw, (0.35, 0.38), (7.20, 1.85),
    align(center)[#tiny[$hat(A)$ 谱半径为 $1$，非主特征值 $|lambda_k| < 1$\
      高频判别分量按 $|lambda_k|^L$ 指数衰减]],
    bg: grey.lighten(38%), w: 0.75pt)

  // 右半幅 多层堆叠过平滑特征坍缩演化 (8.00 .. 17.50)
  rect((8.00, 0.15), (W, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(25%))
  content((12.75, 7.20), anchor: "center", small[*多层堆叠表征坍缩（过平滑）*])

  // L = 0 浅层输入
  rect((8.32, 2.35), (11.02, 6.55), radius: 0.10, fill: grey.lighten(50%), stroke: 0.7pt + ink.lighten(35%))
  content((9.67, 6.20), anchor: "center", tiny[*浅层 $L = 0$*])
  for pt in ((8.80, 5.45), (9.22, 5.10), (8.90, 4.75)) {
    circle(pt, radius: 0.14, fill: accent, stroke: none)
  }
  for pt in ((10.15, 3.85), (10.55, 3.55), (10.25, 3.25)) {
    circle(pt, radius: 0.14, fill: bad, stroke: none)
  }
  line((8.55, 3.45), (10.78, 5.35), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"))
  content((9.67, 2.72), anchor: "center", tiny[方差 $1.47$])

  // L = 3 适度平滑
  rect((11.40, 2.35), (14.10, 6.55), radius: 0.10, fill: okc.lighten(93%), stroke: 0.8pt + okc)
  content((12.75, 6.20), anchor: "center", tiny(text(fill: okc)[*适度 $L = 3$*]))
  for pt in ((12.00, 5.25), (12.22, 5.12), (12.08, 4.98)) {
    circle(pt, radius: 0.14, fill: accent, stroke: none)
  }
  for pt in ((13.30, 3.72), (13.52, 3.58), (13.38, 3.44)) {
    circle(pt, radius: 0.14, fill: bad, stroke: none)
  }
  line((11.62, 3.45), (13.88, 5.35), stroke: (paint: okc, thickness: 0.9pt, dash: "dashed"))
  content((12.75, 2.72), anchor: "center", tiny(text(fill: okc)[簇内聚拢可分]))

  // L = 20 过平滑坍缩
  rect((14.48, 2.35), (17.18, 6.55), radius: 0.10, fill: bad.lighten(93%), stroke: 0.8pt + bad)
  content((15.83, 6.20), anchor: "center", tiny(text(fill: bad)[*过深 $L = 20$*]))
  line((14.92, 3.35), (16.72, 5.45), stroke: 0.75pt + bad.lighten(30%))
  for pt in ((15.66, 4.24), (15.80, 4.40), (15.94, 4.56)) {
    circle(pt, radius: 0.14, fill: accent, stroke: none)
  }
  for pt in ((15.73, 4.32), (15.87, 4.48), (16.01, 4.64)) {
    circle(pt, radius: 0.12, fill: bad, stroke: none)
  }
  content((15.83, 2.72), anchor: "center", tiny(text(fill: bad)[方差 $10^(-3)$]))

  box-node(draw, (8.32, 0.38), (17.18, 1.85),
    align(center)[#tiny[$hat(A)^L -> u_1 u_1^top$ 使节点表示共线并丧失分类边界\
      需引入初始残差 $H^((0))$ 或随机丢边抑制过平滑]],
    bg: bad.lighten(94%), c: bad, w: 0.75pt)
})
