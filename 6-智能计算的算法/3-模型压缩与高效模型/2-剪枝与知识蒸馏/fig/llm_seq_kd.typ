// 自回归语言模型序列蒸馏的反向 KL 模式寻求与策略内自采样纠偏
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板 双峰分布下前向与反向 KL 对比
  rect((0.0, 0.0), (8.45, 7.15), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((4.22, 6.55), anchor: "center", text(weight: "bold")[多峰词表分布下的散度方向选择])

  // 绘制双峰教师分布与两种单峰学生拟合示意
  line((0.80, 3.30), (7.70, 3.30), stroke: 0.75pt + c_grey)
  // 教师双峰 P (灰实线双峰)
  bezier((0.95, 3.30), (2.55, 5.65), (1.75, 3.35), (2.10, 5.65), stroke: 1.0pt + c_grey)
  bezier((2.55, 5.65), (4.22, 3.48), (3.00, 5.65), (3.60, 3.48), stroke: 1.0pt + c_grey)
  bezier((4.22, 3.48), (5.90, 5.55), (4.85, 3.48), (5.45, 5.55), stroke: 1.0pt + c_grey)
  bezier((5.90, 5.55), (7.50, 3.30), (6.35, 5.55), (6.70, 3.35), stroke: 1.0pt + c_grey)
  content((6.55, 5.75), anchor: "center", small(text(fill: c_grey)[教师双峰 $P$]))

  // 前向 KL 均值寻求 (宽橙虚线覆盖中间低谷)
  bezier((1.05, 3.30), (4.22, 4.55), (2.00, 4.45), (3.20, 4.55), stroke: (paint: c_orange, thickness: 1.05pt, dash: "dashed"))
  bezier((4.22, 4.55), (7.40, 3.30), (5.25, 4.55), (6.45, 4.45), stroke: (paint: c_orange, thickness: 1.05pt, dash: "dashed"))
  content((4.22, 4.90), anchor: "center", small(text(fill: c_orange)[前向 KL 摊平]))

  // 反向 KL 模式寻求 (锐利蓝实线锁定左主峰)
  bezier((1.20, 3.30), (2.55, 5.80), (1.85, 3.35), (2.18, 5.80), stroke: 1.2pt + c_blue)
  bezier((2.55, 5.80), (3.95, 3.30), (2.92, 5.80), (3.25, 3.35), stroke: 1.2pt + c_blue)
  content((2.15, 6.02), anchor: "center", small(text(fill: c_blue)[反向 KL]))

  box_node(draw, (0.45, 1.72), (8.00, 2.98),
    small(text(fill: c_orange)[前向 KL 均值寻求覆盖双峰 \ 概率摊入低谷致无意义输出]),
    bg: bg_orange, c: c_orange, w: 0.75pt)

  box_node(draw, (0.45, 0.28), (8.00, 1.52),
    small(text(fill: c_blue)[反向 KL 模式寻求聚焦容量 \ 锁定教师高置信主模式]),
    bg: bg_blue, c: c_blue, w: 0.75pt)

  // 右面板 策略内自采样即时纠偏
  rect((9.05, 0.0), (17.60, 7.15), radius: 0.16, fill: bg_green.lighten(55%), stroke: 0.85pt + c_green)
  content((13.32, 6.55), anchor: "center", text(weight: "bold", fill: c_green)[策略内自采样消除暴露偏差])

  box_node(draw, (9.55, 4.55), (17.10, 5.90),
    [
      #text(weight: "bold", fill: c_blue)[学生自回归采样轨迹] \
      #small[按当前参数生成 $y tilde Q_theta (dot | x)$]
    ],
    bg: white, c: c_blue)

  line((13.32, 4.55), (13.32, 3.95), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (9.55, 2.45), (17.10, 3.95),
    [
      #text(weight: "bold", fill: c_orange)[冻结教师在学生前缀打分] \
      #small[逐位置计算目标分布 $P(dot | x, y_(<t))$]
    ],
    bg: bg_orange, c: c_orange)

  line((13.32, 2.45), (13.32, 1.85), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (9.55, 0.35), (17.10, 1.85),
    [
      #text(weight: "bold", fill: c_green)[真实生成状态即时纠偏] \
      #small[对齐训练与推演状态，遏制误差累积]
    ],
    bg: white, c: c_green)
})
