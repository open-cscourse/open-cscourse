#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 阶段 1：草稿串行猜测
  content((0.2, 6.4), anchor: "west", text(size: 8.5pt, fill: ink)[1. 草稿小模型串行快猜 ($gamma = 4$)])
  let xs = (3.8, 6.7, 9.6, 12.5)
  let dlabels = ($x_1 ~ q_1$, $x_2 ~ q_2$, $x_3 ~ q_3$, $x_4 ~ q_4$)
  rect((0.4, 5.1), (2.7, 5.9), radius: 3pt, fill: panel, stroke: 0.7pt + border)
  content((1.55, 5.5), text(size: 8pt)[前缀 $x_(<=t)$])

  for i in range(4) {
    let cx = xs.at(i)
    rect((cx, 5.1), (cx + 2.0, 5.9), radius: 3pt, fill: accent_light, stroke: 0.7pt + accent)
    content((cx + 1.0, 5.5), text(size: 8pt, fill: ink, dlabels.at(i)))
    let prev_x = if i == 0 { 2.7 } else { xs.at(i - 1) + 2.0 }
    line((prev_x, 5.5), (cx, 5.5), stroke: 0.7pt + accent, mark: (end: ">", size: 0.14))
  }

  // 阶段 2：目标大模型一次前向并行评估
  rect((3.4, 3.0), (16.8, 4.3), radius: 4pt, fill: panel, stroke: 0.9pt + ink)
  content((10.1, 3.88), text(size: 8.5pt, fill: ink)[2. 目标大模型一次前向并行输出 5 个位置真实分布])
  let plabels = ($p_1$, $p_2$, $p_3$, $p_4$, $p_5$)
  let pxs = (4.8, 7.7, 10.6, 13.5, 15.8)
  for i in range(5) {
    let px = pxs.at(i)
    rect((px - 0.65, 3.15), (px + 0.65, 3.62), radius: 2pt, fill: white, stroke: 0.6pt + border)
    content((px, 3.38), text(size: 8pt, plabels.at(i)))
    if i < 4 {
      line((px, 5.1), (px, 4.3), stroke: 0.6pt + muted, mark: (end: ">", size: 0.12))
    }
  }

  // 阶段 3：逐位拒绝采样与残差重采样
  content((0.2, 2.2), anchor: "west", text(size: 8.5pt, fill: ink)[3. 拒绝采样与尾部回退])

  // x1 接受
  rect((3.8, 0.7), (5.8, 1.7), radius: 3pt, fill: good_light, stroke: 0.8pt + good)
  content((4.8, 1.35), text(size: 8pt, fill: good)[接受 $x_1$])
  content((4.8, 0.95), text(size: 7.5pt, fill: muted)[$u <= p_1 / q_1$])
  line((4.8, 3.0), (4.8, 1.7), stroke: 0.7pt + good, mark: (end: ">", size: 0.13))

  // x2 接受
  rect((6.7, 0.7), (8.7, 1.7), radius: 3pt, fill: good_light, stroke: 0.8pt + good)
  content((7.7, 1.35), text(size: 8pt, fill: good)[接受 $x_2$])
  content((7.7, 0.95), text(size: 7.5pt, fill: muted)[$u <= p_2 / q_2$])
  line((7.7, 3.0), (7.7, 1.7), stroke: 0.7pt + good, mark: (end: ">", size: 0.13))

  // x3 拒绝 -> 残差重采样
  rect((8.88, 0.55), (12.42, 1.85), radius: 3pt, fill: bad_light, stroke: 0.8pt + bad)
  content((10.65, 1.5), text(size: 8pt, fill: bad)[拒绝 $x_3$，重采 $x'_3$])
  content((10.65, 0.92), text(size: 7.2pt, fill: ink)[$"norm"(max(0, p_3 - q_3))$])
  line((10.6, 3.0), (10.6, 1.85), stroke: 0.7pt + bad, mark: (end: ">", size: 0.13))

  // x4 与 p5 丢弃并回退 KV
  rect((12.75, 0.7), (16.8, 1.7), radius: 3pt, fill: panel, stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))
  content((14.78, 1.35), text(size: 8pt, fill: muted)[丢弃 $x_4$，回退尾部 KV])
  content((14.78, 0.95), text(size: 7.5pt, fill: accent)[本轮无损净产出 3 词元])
})
