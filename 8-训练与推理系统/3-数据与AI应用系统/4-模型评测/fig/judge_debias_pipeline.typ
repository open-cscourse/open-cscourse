// 大模型自动裁判三大固有偏见与反事实统计校准流水线
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上排：位置与冗长偏见逐步剥离
  rbox(draw, (0.2, 3.1), (5.3, 5.0), [单向原始自动裁判\ 位置与冗长偏见叠加\ 虚高胜率 71.7%], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (6.0, 3.1), (11.2, 5.0), [正反双向位置交换\ 正反向对调取均值\ 消位偏后 59.2%], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.9, 3.1), (17.1, 5.0), [反事实长度逻辑回归\ 置字数差为零取截距\ 等长净胜率 31.5%], fill: green-f, stroke-col: green-s)

  line((5.3, 4.05), (6.0, 4.05), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((11.2, 4.05), (11.9, 4.05), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 下排：抑制自我偏好与人工专家金标校准
  rbox(draw, (0.2, 0.6), (8.2, 2.2), [证据锚定评分量表与异源多裁判委员会\ 抑制同系模型文风自我偏好], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.1, 0.6), (17.1, 2.2), [定期抽样双盲人类专家金标锚点集\ 监控人机 Kappa 信度防止静默失准], fill: green-f, stroke-col: green-s)

  line((8.2, 1.4), (9.1, 1.4), stroke: 0.9pt + green-s, mark: arr(green-s))
  line((14.5, 2.2), (14.5, 3.1), stroke: 0.9pt + green-s, mark: arr(green-s))
})
