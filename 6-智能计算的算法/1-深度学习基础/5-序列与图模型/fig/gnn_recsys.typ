// 6.1.5 图神经网络邻域消息传递聚合与稀疏嵌入推荐双塔架构对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 左半幅 非欧拓扑图与消息传递计算树 (0 .. 6.82)
  rect((0, 0.10), (6.82, 6.20), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((3.41, 5.85), anchor: "center", small(text(fill: accent)[*非欧几里得拓扑图 $G=(V,E)$ 与消息传递聚合*]))

  let p1 = (1.50, 3.75)
  let p2 = (0.62, 4.85)
  let p3 = (2.38, 4.85)
  let p4 = (0.72, 2.55)
  let p5 = (2.34, 2.55)

  line(p1, p2, stroke: 0.85pt + accent)
  line(p1, p3, stroke: 0.85pt + accent)
  line(p1, p4, stroke: 0.85pt + accent)
  line(p2, p3, stroke: 0.75pt + ink.lighten(35%))
  line(p4, p5, stroke: 0.75pt + ink.lighten(35%))
  line(p3, p5, stroke: 0.75pt + ink.lighten(35%))

  circle(p1, radius: 0.30, fill: warn.lighten(86%), stroke: 0.95pt + warn)
  content(p1, anchor: "center", small[*$v_1$*])
  for (pt, lb) in ((p2, [$v_2$]), (p3, [$v_3$]), (p4, [$v_4$]), (p5, [$v_5$])) {
    circle(pt, radius: 0.26, fill: accent.lighten(88%), stroke: 0.8pt + accent)
    content(pt, anchor: "center", tiny[#lb])
  }
  content((1.50, 1.90), anchor: "center", tiny[无序邻居集合 $cal(N)(v_1)$])

  unit(draw, (3.00, 4.60), (4.06, 5.15), tiny[$h_2^((l))$], bg: grey.lighten(35%))
  unit(draw, (3.00, 3.85), (4.06, 4.40), tiny[$h_3^((l))$], bg: grey.lighten(35%))
  unit(draw, (3.00, 3.10), (4.06, 3.65), tiny[$h_4^((l))$], bg: grey.lighten(35%))
  unit(draw, (3.00, 2.25), (4.06, 2.80), tiny[$h_1^((l))$ 自环], bg: warn.lighten(92%), c: warn)

  unit(draw, (4.48, 3.20), (6.56, 4.70),
    align(center)[#tiny[*置换不变聚合*]\ #v(1pt) #tiny[$tilde(d)_i^(-1/2) tilde(d)_j^(-1/2)$\ 或注意力 $alpha_(i j)$]],
    new: true, w: 0.85pt)

  for yy in (4.87, 4.12, 3.37, 2.52) {
    line((4.06, yy), (4.48, 3.95), stroke: 0.7pt + accent, mark: arrow(accent))
  }

  unit(draw, (4.48, 1.98), (6.56, 2.72), tiny[*更新状态 $h_1^((l+1))$*], bg: warn.lighten(90%), c: warn, w: 0.85pt)
  line((5.52, 3.20), (5.52, 2.72), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0.25, 0.28), (6.56, 1.50),
    align(center)[#tiny[聚合算子对邻居编号顺序满足置换不变性\
      整层映射满足置换等变 $F(P X, P A P^top) = P F(X, A)$\
      堆叠层数过深则引发节点特征趋同的过平滑瓶颈]],
    bg: grey.lighten(35%), w: 0.75pt)

  // 右半幅 稀疏嵌入表查找与双塔深度推荐模型 (7.18 .. 14.08)
  rect((7.18, 0.10), (W, 6.20), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((10.63, 5.85), anchor: "center", small[*高基数稀疏嵌入表查找与双塔/交叉深度推荐*])

  unit(draw, (7.45, 1.80), (10.45, 2.38), tiny[用户侧稀疏类别 ID], bg: grey.lighten(35%))
  unit(draw, (10.80, 1.80), (13.80, 2.38), tiny[物品侧稀疏类别 ID], bg: grey.lighten(35%))

  unit(draw, (7.45, 2.78), (10.45, 3.58),
    align(center)[#tiny[*稀疏嵌入表随机查表*]\ #tiny[亿级行映射为稠密向量]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
  unit(draw, (10.80, 2.78), (13.80, 3.58),
    align(center)[#tiny[*稀疏嵌入表随机查表*]\ #tiny[高基数符号转低维嵌入]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((8.95, 2.38), (8.95, 2.78), stroke: 0.75pt + ink, mark: arrow(ink))
  line((12.30, 2.38), (12.30, 2.78), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (7.68, 3.98), (10.22, 4.58), tiny[*用户塔 MLP 编码 $e_u$*], new: true, w: 0.85pt)
  unit(draw, (11.03, 3.98), (13.57, 4.58), tiny[*物品塔 MLP 编码 $e_i$*], new: true, w: 0.85pt)

  line((8.95, 3.58), (8.95, 3.98), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.30, 3.58), (12.30, 3.98), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.68, 4.95), (13.57, 5.50),
    tiny[*内积召回 $chevron.l e_u, e_i chevron.r$ 或二阶特征交叉精排 $hat(y)_(u,i)$*],
    bg: okc.lighten(90%), c: okc, w: 0.9pt)
  line((8.95, 4.58), (9.95, 4.95), stroke: 0.85pt + okc, mark: arrow(okc))
  line((12.30, 4.58), (11.30, 4.95), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (7.45, 0.28), (13.80, 1.50),
    align(center)[#tiny[用户与物品行为交互等价于二部图协同过滤\
      海量稀疏嵌入表查表几乎不含浮点乘加运算\
      却产生大量随机内存读取，受限于容量与内存带宽]],
    new: true, w: 0.75pt)
})
