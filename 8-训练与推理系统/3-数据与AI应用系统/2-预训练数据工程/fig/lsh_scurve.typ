// 8.3.2 条带化 LSH 候选触发概率 S 形阶跃曲线
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  let x0 = 1.4
  let y0 = 1.3
  let pw = 7.7
  let ph = 5.4

  // 绘图底板与网格
  rect((x0, y0), (x0 + pw, y0 + ph), fill: gray-f, stroke: 0.6pt + gray-s)
  for k in (1, 2, 3, 4) {
    let gx = x0 + pw * k / 5
    line((gx, y0), (gx, y0 + ph), stroke: (paint: rgb("#cbd5e1"), thickness: 0.5pt))
    content((gx, y0 - 0.35), small[#(k * 2 / 10)])
  }
  for k in (1, 2, 3, 4) {
    let gy = y0 + ph * k / 5
    line((x0, gy), (x0 + pw, gy), stroke: (paint: rgb("#cbd5e1"), thickness: 0.5pt))
    content((x0 - 0.48, gy), small[#(k * 2 / 10)])
  }
  content((x0, y0 - 0.35), small[0])
  content((x0 + pw, y0 - 0.35), small[1.0])
  content((x0 - 0.48, y0), small[0])
  content((x0 - 0.48, y0 + ph), small[1.0])

  // 坐标轴
  line((x0, y0), (x0 + pw + 0.35, y0), stroke: 0.9pt + ink, mark: arr(ink))
  line((x0, y0), (x0, y0 + ph + 0.35), stroke: 0.9pt + ink, mark: arr(ink))
  content((x0 + pw / 2, y0 - 0.85), [真实杰卡德相似度 $s = "Jaccard"(A, B)$])
  content((x0 + 2.1, y0 + ph + 0.42), [候选触发概率 $P_("cand")(s)$])

  // 单签名线性基准 P = s
  line((x0, y0), (x0 + pw, y0 + ph), stroke: (paint: gray-s, thickness: 0.9pt, dash: "dashed"))

  // 曲线 1: b=20, r=5 (tau approx 0.55)
  let pts_a = ()
  for i in range(0, 61) {
    let s = i / 60.0
    let p = 1.0 - calc.pow(1.0 - calc.pow(s, 5), 20)
    pts_a.push((x0 + s * pw, y0 + p * ph))
  }
  line(..pts_a, stroke: 1.6pt + blue-s)

  // 曲线 2: b=9, r=13 (tau approx 0.84)
  let pts_b = ()
  for i in range(0, 61) {
    let s = i / 60.0
    let p = 1.0 - calc.pow(1.0 - calc.pow(s, 13), 9)
    pts_b.push((x0 + s * pw, y0 + p * ph))
  }
  line(..pts_b, stroke: 1.6pt + orange-s)

  // 拐点虚线
  let tx1 = x0 + 0.549 * pw
  line((tx1, y0), (tx1, y0 + ph), stroke: (paint: blue-s, thickness: 0.75pt, dash: "dotted"))
  content((tx1 - 1.3, y0 + 4.35), small[#text(fill: blue-s)[拐点 $tau approx 0.55$]])

  let tx2 = x0 + 0.844 * pw
  line((tx2, y0), (tx2, y0 + ph), stroke: (paint: orange-s, thickness: 0.75pt, dash: "dotted"))
  content((tx2 - 1.2, y0 + 1.65), small[#text(fill: orange-s)[拐点 $tau approx 0.84$]])

  // 右侧图例与公式说明卡片 (宽度 7.7)
  rbox(draw, (9.8, 4.7), (17.5, 6.7), [触发概率 $P_("cand")(s) = 1 - (1 - s^r)^b$\ 阶跃拐点 $tau approx (1 / b)^(1 / r)$], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (9.8, 2.6), (17.5, 4.35), [蓝线 $(b=20, r=5)$ 通用近似去重\ 低相似误碰率 $<0.7%$，改写召回 $>99.9%$], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.8, 0.55), (17.5, 2.25), [橙线 $(b=9, r=13)$ 高阈值严苛去重\ 灰虚线 $P = s$ 无条带单维哈希基准], fill: orange-f, stroke-col: orange-s)
})
