// 5.2.6 理想缓存模型、红蓝卵石访存下界与缓存无关递归二分矩阵分治示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图 [0, 6.68]: 理想缓存模型 (M, B) 与红蓝卵石下界
  let lw = 6.68
  rect((0, 0.10), (lw, 7.15), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((lw / 2, 6.80), anchor: "center",
    small(text(fill: accent)[*理想缓存模型与红蓝卵石访存下界*]))

  unit(draw, (0.30, 5.15), (2.92, 6.38),
    align(center)[#small(text(fill: warn)[*快速缓存（红卵石）*]) \ #v(1pt)
      #tiny[容量 $M$ 个元素 \ 高瘦假设 $M = Omega(B^2)$]],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  unit(draw, (3.76, 5.15), (6.38, 6.38),
    align(center)[#small(text(fill: accent)[*慢速主存（蓝卵石）*]) \ #v(1pt)
      #tiny[最优离线替换策略 \ 统计缺失 $Q(N; M, B)$]],
    bg: white, c: accent, w: 0.8pt)

  line((2.98, 5.90), (3.70, 5.90), stroke: 0.9pt + ink, mark: arrow(ink))
  line((3.70, 5.62), (2.98, 5.62), stroke: 0.9pt + ink, mark: arrow(ink))
  content((3.34, 6.14), anchor: "center", tiny[行宽 $B$])

  unit(draw, (0.30, 2.30), (6.38, 4.82),
    align(center)[#small(text(fill: ink)[*洪加威与孔祥重红蓝卵石几何体积上界*]) \ #v(2pt)
      #tiny[每轮片上驻留加换入不超 $2 M$ 元素（面积 $O(M)$）\ 由卢米斯与惠特尼不等式，单轮至多算 $O(M^(3\/2))$ 次 \ 覆盖全部 $N^3$ 次乘加至少需 $Omega(N^3 \/ M^(3\/2))$ 轮换入 \ 每轮搬运 $O(M \/ B)$ 条缓存行，导出经典矩阵乘下界]],
    bg: white, c: ink.lighten(25%), w: 0.75pt)

  unit(draw, (0.35, 0.36), (6.33, 1.98),
    align(center)[#small(text(fill: warn)[$Q(N; M, B) = Omega(N^3 / (B sqrt(M)))$]) \ #v(1pt)
      #tiny[顺序扫描 $Theta(N \/ B)$，高瘦缓存下矩阵转置 $Theta(N^2 \/ B)$]],
    bg: gold.lighten(91%), c: gold, w: 0.8pt)

  // 右半图 [7.00, 13.86]: 缓存无关递归二分分治树同时拟合多级缓存
  let rx1 = 7.00
  let rx2 = 13.86
  let rw = rx2 - rx1
  rect((rx1, 0.10), (rx2, 7.15), radius: 0.12, fill: okcol.lighten(95%), stroke: 0.8pt + okcol)
  content((rx1 + rw / 2, 6.80), anchor: "center",
    small(text(fill: okcol)[*缓存无关（Cache-Oblivious）递归二分分治*]))

  let cx = rx1 + rw / 2
  unit(draw, (cx - 2.48, 5.76), (cx + 2.48, 6.38),
    tiny[*根问题 $N times N$*（代码不含硬件参数 $M$）], bg: white, c: ink, w: 0.75pt)

  line((rx1 + 0.25, 5.42), (rx2 - 0.25, 5.42), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"))
  content((rx2 - 0.30, 5.58), anchor: "east", tiny(text(fill: purple)[*自动拟合 L3 容量 $M_3$*]))

  let lv1_x = (cx - 1.56, cx + 1.56)
  for x in lv1_x {
    line((cx, 5.76), (x, 5.10), stroke: 0.75pt + ink, mark: arrow(ink))
    unit(draw, (x - 1.32, 4.46), (x + 1.32, 5.10),
      tiny[子问题 $(N \/ 2) times (N \/ 2)$], bg: purple.lighten(90%), c: purple, w: 0.7pt)
  }

  line((rx1 + 0.25, 4.10), (rx2 - 0.25, 4.10), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  content((rx2 - 0.30, 4.26), anchor: "east", tiny(text(fill: accent)[*自动拟合 L2 容量 $M_2$*]))

  let lv2_x = (cx - 2.34, cx - 0.78, cx + 0.78, cx + 2.34)
  for idx in range(4) {
    let px = if idx < 2 { lv1_x.at(0) } else { lv1_x.at(1) }
    let x = lv2_x.at(idx)
    line((px, 4.46), (x, 3.80), stroke: 0.7pt + ink, mark: arrow(ink))
    unit(draw, (x - 0.68, 3.20), (x + 0.68, 3.80),
      tiny[$N \/ 4$ 块], bg: accent.lighten(88%), c: accent, w: 0.7pt)
  }

  line((rx1 + 0.25, 2.84), (rx2 - 0.25, 2.84), stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"))
  content((rx2 - 0.30, 3.00), anchor: "east", tiny(text(fill: okcol)[*自动拟合 L1 容量 $M_1$（$3 n_0^2 <= M_1$）*]))

  for idx in range(4) {
    let x = lv2_x.at(idx)
    line((x, 3.20), (x, 2.54), stroke: 0.7pt + okcol, mark: arrow(okcol))
    unit(draw, (x - 0.68, 1.94), (x + 0.68, 2.54),
      tiny[驻留叶核], bg: okcol.lighten(84%), c: okcol, w: 0.75pt)
  }

  unit(draw, (rx1 + 0.24, 0.36), (rx2 - 0.24, 1.66),
    align(center)[#tiny[递推 $Q(n) = 8 Q(n \/ 2) + O(1)$ 在 $3 n_0^2 <= M_k$ 层收敛 \ 无参代码在 L1、L2、L3 同时达 $Theta(N^3 \/ (B sqrt(M_k)))$]],
    bg: white, c: okcol, w: 0.75pt)
})
