#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Diagonal vs Kronecker preconditioning (0..7.5, 0..6.5)
  rect((0, 0), (7.5, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((3.75, 6.02), anchor: "center", small[*对角缩放与克罗内克因子预条件*])

  unit(draw, (0.38, 3.42), (7.12, 5.45),
    align(center)[*AdamW 展平对角缩放* \ #v(2pt)
      #tiny[$Delta W = - eta hat(M)_t / (sqrt(hat(V)_t) + epsilon)$ \ 忽略行列交叉耦合，奇异谱仍高度分化]],
    bg: grey, c: ink, w: 0.75pt)

  unit(draw, (0.38, 0.45), (7.12, 3.00),
    align(center)[#text(fill: accent)[*Shampoo 双侧克罗内克预条件*] \ #v(2pt)
      #tiny[$Delta W = - eta L_t^(-1\/4) G_t R_t^(-1\/4)$ \ 存储降至 $O(m^2 + n^2)$，但需周期性矩阵幂根]],
    bg: accent.lighten(94%), c: accent, w: 0.75pt)

  // Right panel: Muon Newton-Schulz orthogonalization pipeline (8.0..17.4, 0..6.5)
  let x2 = 8.0
  rect((x2, 0), (17.4, 6.5), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((x2 + 4.70, 6.02), anchor: "center", small(text(fill: accent)[*Muon 五次牛顿-舒尔茨无求逆谱白化*]))

  unit(draw, (8.36, 3.45), (11.12, 5.38),
    tiny[*动量归一化* \ $M_t = U Sigma V^top$ \ $X_0 = M_t / norm(M_t)_F$],
    bg: white, c: ink, w: 0.75pt)
  line((11.12, 4.41), (11.52, 4.41), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (11.52, 3.45), (14.62, 5.38),
    tiny[#text(fill: accent)[*5 步多项式迭代*] \ $a X_k + b A_k X_k$ \ $+ c A_k^2 X_k$],
    new: true, w: 0.8pt)
  line((14.62, 4.41), (15.02, 4.41), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (15.02, 3.45), (17.06, 5.38),
    tiny[#text(fill: ok_col)[*正交因子*] \ $U V^top$ \ $sigma_i approx 1$],
    bg: ok_col.lighten(91%), c: ok_col, w: 0.8pt)

  // Singular value spectrum flattening comparison box
  rect((8.36, 1.38), (17.06, 3.05), radius: 0.10, fill: grey, stroke: 0.7pt + ink.lighten(30%))
  // Left bars: skewed singular values
  rect((8.85, 1.62), (9.15, 2.82), fill: bad.lighten(25%), stroke: none)
  rect((9.30, 1.62), (9.60, 2.15), fill: bad.lighten(45%), stroke: none)
  rect((9.75, 1.62), (10.05, 1.82), fill: bad.lighten(60%), stroke: none)
  rect((10.20, 1.62), (10.50, 1.70), fill: bad.lighten(70%), stroke: none)
  content((11.45, 2.22), anchor: "center", tiny[分化奇异谱])

  line((12.35, 2.22), (13.15, 2.22), stroke: 0.9pt + accent, mark: arrow(accent))

  // Right bars: whitened singular values
  for i in range(4) {
    let bx = 13.45 + i * 0.45
    rect((bx, 1.62), (bx + 0.30, 2.58), fill: ok_col.lighten(20%), stroke: none)
  }
  content((16.12, 2.22), anchor: "center", tiny(text(fill: ok_col)[奇异值压平]))

  unit(draw, (8.36, 0.35), (17.06, 1.12),
    tiny[纯 BF16 矩阵乘免存二阶矩；嵌入与一维层归 AdamW],
    bg: accent.lighten(93%), c: accent, w: 0.65pt)
})
