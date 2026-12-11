// 向量单元的一条通路与它支持的几种算子，以及用分段线性插值求激活函数的做法。
// 右边的折线是把 tanh 在 6 段上各用一条直线代替的结果。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  // 左：向量单元的一条通路
  content((0.2, 4.3), anchor: "west", strong(small[向量单元的一条通路]))
  rect((0.2, 1.4), (7.4, 3.9), stroke: (paint: accent, thickness: 1pt), fill: accent.lighten(95%),
    radius: 0.12)
  let stage(x, body, w: 1.2) = unit(draw, (x, 2.3), (x + w, 3.1), small(body), new: true)
  stage(0.5, [查找表\ 取系数])
  stage(2.3, [乘])
  stage(3.7, [加])
  stage(5.1, [比较\ 与选择], w: 1.5)
  for x in (1.7, 3.5, 4.9) { line((x, 2.7), (x + 0.6, 2.7), stroke: 0.8pt + ink, mark: ar) }
  line((-0.5, 2.7), (0.5, 2.7), stroke: 0.8pt + ink, mark: ar)
  line((6.6, 2.7), (7.7, 2.7), stroke: 0.8pt + ink, mark: ar)
  content((-0.6, 2.7), anchor: "east", small[便笺\ 上的\ 向量])
  content((7.8, 2.7), anchor: "west", small[写回\ 便笺])
  content((0.3, 2.0), anchor: "north-west", small[
    池化只用最后一级的比较与选择；归一化把 $gamma (x - mu) \/ sigma + beta$ 化成一次乘加；\
    激活先按输入落在哪一段查出系数，再做同一次乘加。一条通路轮流支持这些算子。])
  // 右：分段线性插值
  let ox = 9.6
  let sx = 0.62
  let sy = 0.95
  content((ox + 1.9, 4.3), anchor: "center", strong(small[用 6 段直线代替 tanh]))
  line((ox - 0.1, 2.7), (ox + 4.0, 2.7), stroke: 0.7pt + ink, mark: ar)
  line((ox + 1.9, 1.3), (ox + 1.9, 4.0), stroke: 0.7pt + ink, mark: ar)
  content((ox + 4.0, 2.55), anchor: "north-east", text(size: 6pt)[$x$])
  content((ox + 2.0, 4.0), anchor: "north-west", text(size: 6pt)[$tanh x$])
  let pts = ()
  for i in range(0, 65) {
    let x = -3.0 + i * 6.0 / 64.0
    pts.push((ox + 1.9 + x * sx, 2.7 + calc.tanh(x) * sy))
  }
  line(..pts, stroke: 1pt + luma(140))
  let seg = ()
  for i in range(0, 7) {
    let x = -3.0 + i * 1.0
    seg.push((ox + 1.9 + x * sx, 2.7 + calc.tanh(x) * sy))
  }
  line(..seg, stroke: 1.2pt + accent)
  for (px, py) in seg { circle((px, py), radius: 0.06, fill: accent, stroke: none) }
  content((ox + 1.9, 1.15), anchor: "north", small[
    每段存一对系数 $a_i$ 与 $b_i$，硬件按 $a_i x + b_i$ 求值。\
    段数翻倍，最大误差降到约四分之一。])
})
