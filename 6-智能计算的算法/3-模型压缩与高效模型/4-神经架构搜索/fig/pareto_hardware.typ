// 精度与真机延迟双目标帕累托最优前沿及异构平台档位。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.8
  let oy = 1.1
  line((ox, oy), (16.0, oy), stroke: 0.9pt + slate_s, mark: arrow(slate_s))
  line((ox, oy), (ox, 6.4), stroke: 0.9pt + slate_s, mark: arrow(slate_s))
  content((9.0, 0.4), anchor: "center", small[目标设备实测推理延迟 $"Lat"(a)$（越左越快）])
  content((0.75, 3.75), angle: 90deg, anchor: "center", small[验证集准确率 $"Acc"(a)$])

  // 被支配的次优内部点
  let dom_pts = ((5.5, 2.5), (7.0, 3.0), (8.5, 3.4), (10.2, 3.65), (12.0, 4.5))
  for pt in dom_pts {
    circle(pt, radius: 0.11, fill: slate_f, stroke: 0.75pt + slate_s)
  }
  box_node(draw, (3.6, 1.35), (8.2, 2.2), [被支配的次优候选架构], fill_c: slate_f, stroke_c: slate_s)

  // 帕累托最优前沿折线
  let p_pts = ((2.8, 2.2), (4.6, 3.6), (7.4, 4.6), (11.0, 5.2), (14.6, 5.5))
  for i in range(4) {
    line(p_pts.at(i), p_pts.at(i + 1), stroke: 1.4pt + blue_s)
  }
  for pt in p_pts {
    circle(pt, radius: 0.14, fill: blue_s, stroke: 0.8pt + white)
  }

  // 同计算量多分支碎片网络反例点
  let bad_pt = (12.5, 3.45)
  circle(bad_pt, radius: 0.14, fill: orange_f, stroke: 1.1pt + orange_s)
  line((12.35, 3.50), (7.60, 4.55), stroke: (paint: orange_s, thickness: 0.85pt, dash: "dashed"), mark: arrow(blue_s))
  box_node(draw, (9.2, 1.45), (15.6, 2.85),
    [同计算量多分支碎片网络 \ #small[受访存带宽拖累偏离前沿]],
    fill_c: orange_f, stroke_c: orange_s)
  line((12.5, 2.85), (12.5, 3.27), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // 三档目标平台选型标签
  box_node(draw, (2.1, 4.4), (5.6, 5.35), [微控制器低内存档], fill_c: green_f, stroke_c: green_s)
  line((3.1, 4.4), (2.85, 2.4), stroke: 0.8pt + green_s, mark: arrow(green_s))

  box_node(draw, (5.9, 5.4), (9.6, 6.35), [移动处理器均衡档], fill_c: blue_f, stroke_c: blue_s)
  line((7.55, 5.4), (7.43, 4.8), stroke: 0.8pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (11.2, 5.85), (15.2, 6.8), [云端加速卡高精档], fill_c: blue_f, stroke_c: blue_s)
  line((14.3, 5.85), (14.55, 5.66), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
})
