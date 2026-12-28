// 8.3.2 MinHash 条带化 LSH 碰撞机制与 S 形候选触发概率曲线
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左面板外框 (x: 0.0 .. 7.55, y: 0.0 .. 7.20)
  rect((0.0, 0.0), (7.55, 7.20), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((3.77, 6.84), anchor: "center", text(weight: "bold", fill: accent, [MinHash 签名条带化分桶与连通分量去重]))

  // 步骤 1 文档转 n-gram 集合
  unit(draw, (0.22, 5.45), (3.62, 6.45), bg: white, c: accent, [
    #small[*文档 $A$ 的 $n$-gram 集*]\
    #tiny[$S(A) = \{g_1, g_2, g_4, g_5\}$]
  ])
  unit(draw, (3.92, 5.45), (7.33, 6.45), bg: white, c: accent, [
    #small[*近似改写文档 $B$ 集合*]\
    #tiny[$S(B) = \{g_1, g_2, g_4, g_6\}$]
  ])

  line((1.92, 5.45), (1.92, 5.08), stroke: 0.75pt + accent, mark: arrow(accent))
  line((5.62, 5.45), (5.62, 5.08), stroke: 0.75pt + accent, mark: arrow(accent))

  // 步骤 2 K = b * r 个置换哈希提取定长签名并划分为 b 个条带
  unit(draw, (0.22, 3.25), (3.62, 5.08), bg: white, c: purp, [
    #small[*签名 $M(A)$（$b$ 带 $times$ $r$ 行）*]\
    #tiny[带 1 `[12, 07, 45]` 相同\ 带 2 `[31, 88, 19]` 相异\ 共 $K = b r$ 维最小哈希值]
  ])
  unit(draw, (3.92, 3.25), (7.33, 5.08), bg: white, c: purp, [
    #small[*签名 $M(B)$（$b$ 带 $times$ $r$ 行）*]\
    #tiny[带 1 `[12, 07, 45]` 相同\ 带 2 `[31, 04, 19]` 相异\ 单维相等概率严格等于 $s$]
  ])

  // 条带 1 碰撞落入同一哈希桶
  line((1.92, 3.25), (3.30, 2.75), stroke: 0.8pt + amb, mark: arrow(amb))
  line((5.62, 3.25), (4.25, 2.75), stroke: 0.8pt + amb, mark: arrow(amb))

  unit(draw, (0.35, 1.66), (7.20, 2.75), bg: amb.lighten(90%), c: amb, [
    #small[*LSH 条带哈希分桶碰撞（任一条带 $r$ 行全同即入同桶）*]\
    #tiny[条带 1 键 `(band=1, 12, 07, 45)` 落入同桶，生成候选相似对 $(A, B)$]
  ])

  line((3.77, 1.66), (3.77, 1.30), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (0.35, 0.22), (7.20, 1.30), bg: okc.lighten(90%), c: okc, [
    #small[*并查集连通分量聚类裁剪*]\
    #tiny[合并传递相似对 $(A, B), (B, C)$ 为连通分量，仅保留首篇代表元 $A$]
  ])

  // 右面板外框 S 形曲线图 (x: 7.80 .. 14.20, y: 0.0 .. 7.20)
  rect((7.80, 0.0), (14.20, 7.20), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((11.00, 6.84), anchor: "center", text(weight: "bold", fill: amb, [LSH 候选触发概率 $P_("cand")(s) = 1 - (1 - s^r)^b$]))

  // 绘图坐标区 x0=8.65, y0=1.95, w=5.00, h=4.15
  let x0 = 8.65
  let y0 = 1.95
  let pw = 5.00
  let ph = 4.15

  // 白色绘图底板与网格线
  rect((x0, y0), (x0 + pw, y0 + ph), fill: white, stroke: 0.5pt + grey)
  for k in (1, 2, 3, 4) {
    let gx = x0 + pw * k / 5
    line((gx, y0), (gx, y0 + ph), stroke: (paint: grey, thickness: 0.45pt))
    content((gx, y0 - 0.22), anchor: "center", tiny[#(k * 2 / 10)])
  }
  for k in (1, 2, 3, 4) {
    let gy = y0 + ph * k / 5
    line((x0, gy), (x0 + pw, gy), stroke: (paint: grey, thickness: 0.45pt))
    content((x0 - 0.28, gy), anchor: "center", tiny[#(k * 2 / 10)])
  }
  content((x0, y0 - 0.22), anchor: "center", tiny[0])
  content((x0 + pw, y0 - 0.22), anchor: "center", tiny[1.0])
  content((x0 - 0.28, y0), anchor: "center", tiny[0])
  content((x0 - 0.28, y0 + ph), anchor: "center", tiny[1.0])

  // 坐标轴线
  line((x0, y0), (x0 + pw + 0.15, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + ph + 0.15), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + pw / 2, y0 - 0.54), anchor: "center", tiny[真实杰卡德相似度 $s = "Jaccard"(A, B)$])
  content((x0 + 1.15, y0 + ph + 0.22), anchor: "center", tiny[入桶碰撞概率 $P_("cand")$])

  // 基准对角线 P = s
  line((x0, y0), (x0 + pw, y0 + ph), stroke: (paint: ink.lighten(45%), thickness: 0.7pt, dash: "dashed"))

  // 曲线 A: b=20, r=5 (阈值 tau approx 0.55)
  let pts_a = ()
  for i in range(0, 51) {
    let s = i / 50.0
    let p = 1.0 - calc.pow(1.0 - calc.pow(s, 5), 20)
    pts_a.push((x0 + s * pw, y0 + p * ph))
  }
  line(..pts_a, stroke: 1.35pt + accent)

  // 曲线 B: b=9, r=13 (阈值 tau approx 0.84)
  let pts_b = ()
  for i in range(0, 51) {
    let s = i / 50.0
    let p = 1.0 - calc.pow(1.0 - calc.pow(s, 13), 9)
    pts_b.push((x0 + s * pw, y0 + p * ph))
  }
  line(..pts_b, stroke: 1.35pt + warn)

  // 拐点阈值虚线 tau approx 0.55
  let tx = x0 + 0.549 * pw
  line((tx, y0), (tx, y0 + ph), stroke: (paint: accent, thickness: 0.65pt, dash: "dotted"))
  content((tx - 0.82, y0 + 3.42), anchor: "center", tiny[#text(fill: accent)[拐点 $tau approx 0.55$]])
  content((x0 + 4.18, y0 + 1.48), anchor: "center", tiny[#text(fill: warn)[$tau approx 0.84$]])

  // 底部图例框 (y: 0.18 .. 1.18)
  unit(draw, (7.92, 0.18), (14.08, 1.18), bg: white, c: ink, [
    #tiny[青线 $(b=20, r=5)$ | 红线 $(b=9, r=13)$ 高相似阈值\ 灰虚线 $P = s$ 单签名基准，阶跃拐点满足 $tau approx (1 / b)^(1 / r)$]
  ])
})
