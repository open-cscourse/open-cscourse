// 6.1.5 非规则图压缩稀疏行（CSR）存储与置换等变消息传递范式
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左半幅 非规则拓扑图与 CSR 稀疏邻接数组 (0 .. 8.45)
  rect((0, 0.15), (8.45, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(25%))
  content((4.22, 7.20), anchor: "center", small[*非规则图拓扑与 CSR 稀疏存储*])

  let p0 = (1.75, 5.40)
  let p1 = (0.70, 6.38)
  let p2 = (2.85, 6.38)
  let p3 = (0.75, 4.42)
  let p4 = (2.85, 4.42)

  line(p0, p1, stroke: 1.0pt + accent)
  line(p0, p2, stroke: 1.0pt + accent)
  line(p0, p3, stroke: 1.0pt + accent)
  line(p1, p2, stroke: 0.75pt + ink.lighten(40%))
  line(p2, p4, stroke: 0.75pt + ink.lighten(40%))
  line(p3, p4, stroke: 0.75pt + ink.lighten(40%))

  circle(p0, radius: 0.36, fill: bad.lighten(86%), stroke: 0.95pt + bad)
  content(p0, anchor: "center", small[*$v_0$*])
  for (pt, lb) in ((p1, [$v_1$]), (p2, [$v_2$]), (p3, [$v_3$]), (p4, [$v_4$])) {
    circle(pt, radius: 0.32, fill: accent.lighten(88%), stroke: 0.8pt + accent)
    content(pt, anchor: "center", tiny[#lb])
  }

  box-node(draw, (3.45, 4.25), (8.12, 6.50),
    align(center)[#tiny[*CSR 双数组*]\ #v(2pt)
      #tiny[`row_ptr`: `[0,3,5,8]`]\
      #tiny[`col_idx`: `[1,2,3, 0,2]`]\
      #tiny[$v_0$ 邻域区间 `[0..3)`]],
    bg: grey.lighten(38%), w: 0.75pt)

  box-node(draw, (0.35, 2.25), (3.65, 3.45),
    align(center)[#tiny[*`row_ptr[0..1]`*]\ #tiny[`0 -> 3`（度 $3$）]],
    hi: true, w: 0.8pt)
  box-node(draw, (4.15, 2.25), (8.12, 3.45),
    align(center)[#tiny[*`col_idx[0..2]`*]\ #tiny[连续存放 `1, 2, 3`]],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)
  line((3.65, 2.85), (4.15, 2.85), stroke: 0.85pt + accent, mark: arrow(accent))

  box-node(draw, (0.35, 0.38), (8.12, 1.78),
    align(center)[#tiny[仅按行连续存储非零边索引\
      空间由 $cal(O)(N^2)$ 降至 $cal(O)(|V| + |E|)$]],
    bg: grey.lighten(35%), w: 0.75pt)

  // 右半幅 置换等变消息传递聚合更新 (8.90 .. 17.50)
  rect((8.90, 0.15), (W, 7.65), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((13.20, 7.20), anchor: "center", small(text(fill: accent)[*置换不变聚合与消息传递更新*]))

  box-node(draw, (9.28, 5.75), (11.02, 6.45), tiny[$h_1^((l))$], bg: grey.lighten(35%))
  box-node(draw, (9.28, 4.78), (11.02, 5.48), tiny[$h_2^((l))$], bg: grey.lighten(35%))
  box-node(draw, (9.28, 3.80), (11.02, 4.50), tiny[$h_3^((l))$], bg: grey.lighten(35%))
  box-node(draw, (9.28, 2.20), (11.02, 2.98), tiny[自身 $h_0^((l))$], bg: bad.lighten(92%), c: bad)

  box-node(draw, (11.72, 4.05), (14.68, 6.18),
    align(center)[#tiny[*对称集合聚合*]\ #small[`AGG`]\ #tiny[求和 / 均值 / 注意力]],
    hi: true, w: 0.85pt)

  for yy in (6.10, 5.13, 4.15) {
    line((11.02, yy), (11.72, 5.12), stroke: 0.75pt + accent, mark: arrow(accent))
  }

  box-node(draw, (11.72, 2.10), (14.68, 3.12),
    align(center)[#tiny[*状态更新* `UPDATE`]],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)
  line((13.20, 4.05), (13.20, 3.12), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.02, 2.59), (11.72, 2.59), stroke: 0.85pt + bad, mark: arrow(bad))

  box-node(draw, (15.25, 2.10), (17.15, 3.12), small[*$h_0^((l+1))$*], bg: bad.lighten(90%), c: bad, w: 0.9pt)
  line((14.68, 2.61), (15.25, 2.61), stroke: 0.9pt + bad, mark: arrow(bad))

  box-node(draw, (9.28, 0.38), (17.15, 1.78),
    align(center)[#tiny[`AGG` 与邻居次序无关且全图共享权重\
      满足置换等变 $F(P X, P A P^top) = P F(X, A)$]],
    hi: true, w: 0.75pt)
})
