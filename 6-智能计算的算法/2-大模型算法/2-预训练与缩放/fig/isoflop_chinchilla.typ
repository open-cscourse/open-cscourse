#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.80
  let oy = 1.05
  line((ox, oy), (12.10, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.75), stroke: 0.85pt + ink, mark: arrow(ink))

  content((6.95, 0.38), anchor: "center", sm[参数量对数 $log_(10) N$（沿同曲线右移则词元数 $D$ 反比减少）])
  content((0.85, 3.45), anchor: "center", sm[验证\ 交叉熵\ 损失 $L$])

  // 三条等算力 U 形曲线
  bezier((2.35, 5.20), (7.15, 5.15), (3.85, 3.85), (5.65, 3.85), stroke: 0.95pt + slt_s)
  circle((4.75, 4.18), radius: 0.10, fill: blue_s, stroke: none)
  content((7.30, 5.15), anchor: "west", sm[预算 $C_1$])

  bezier((3.85, 4.35), (8.85, 4.30), (5.45, 2.85), (7.25, 2.85), stroke: 1.05pt + slt_s)
  circle((6.35, 3.20), radius: 0.10, fill: blue_s, stroke: none)
  content((9.00, 4.30), anchor: "west", sm[预算 $C_2$])

  bezier((5.35, 3.50), (10.75, 3.45), (7.05, 1.80), (8.85, 1.80), stroke: 1.15pt + ink)
  circle((7.95, 2.18), radius: 0.11, fill: grn_s, stroke: none)
  content((7.95, 1.50), anchor: "center", sm(text(fill: grn_s)[Chinchilla（70B）]))

  // 右翼欠拟合点 Gopher
  circle((10.25, 3.05), radius: 0.11, fill: org_s, stroke: none)
  content((10.35, 3.65), anchor: "center", sm(text(fill: org_s)[Gopher（280B）]))

  // 最优幂律谷底连线
  line((4.35, 4.43), (8.25, 1.99), stroke: (paint: blue_s, thickness: 1.15pt, dash: "dashed"))
  content((3.10, 2.35), anchor: "center", sm(text(fill: slt_s)[参数偏小\ 容量受限]))

  // 右侧说明卡片
  card(draw, (12.45, 3.55), (17.75, 5.35),
    [参数过大而数据欠拟合\ 挤占词元数致损失偏离谷底],
    bg: org_f, st: org_s)

  card(draw, (12.45, 1.25), (17.75, 3.05),
    [谷底计算最优分配轨迹\ $N_("opt") prop C^(0.5), quad D_("opt") prop C^(0.5)$\ 最优词参比约 20],
    bg: blue_f, st: blue_s)
})
