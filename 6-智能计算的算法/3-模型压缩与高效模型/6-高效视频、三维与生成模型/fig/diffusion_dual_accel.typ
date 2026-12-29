#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((8.3, 5.15), small[单步主干侧以 16 比特低秩旁路吸收离群值释放 4 比特张量核])
  card(draw, (0.0, 3.2), (3.7, 4.75), [单步去噪特征\ #small[含跨通道离群值]], sc: grey-s, fc: grey-f)
  card(draw, (4.3, 3.2), (8.2, 4.75), [16 比特低秩旁路\ #small[秩 32 吸收尖峰]], sc: blue-s, fc: blue-f)
  card(draw, (8.8, 3.2), (12.5, 4.75), [4 比特残差主干\ #small[分布紧致低误差]], sc: green-s, fc: green-f)
  card(draw, (13.1, 3.2), (16.6, 4.75), [单步耗时骤降\ #small[省显存逾三倍]], sc: green-s, fc: green-f)

  line((3.7, 3.98), (4.3, 3.98), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((8.2, 3.98), (8.8, 3.98), stroke: 0.85pt + green-s, mark: arrow(green-s))
  line((12.5, 3.98), (13.1, 3.98), stroke: 0.85pt + green-s, mark: arrow(green-s))

  content((8.3, 2.35), small[采样步数侧结合高阶积分求解、引导蒸馏与一致性直映])
  card(draw, (0.0, 0.4), (3.7, 1.95), [50 步双路引导\ #small[100 次骨干求值]], sc: orange-s, fc: orange-f)
  card(draw, (4.3, 0.4), (8.2, 1.95), [高阶指数积分器\ #small[免训练至 10 步]], sc: blue-s, fc: blue-f)
  card(draw, (8.8, 0.4), (12.5, 1.95), [引导与轨迹蒸馏\ #small[合并双路直映起点]], sc: blue-s, fc: blue-f)
  card(draw, (13.1, 0.4), (16.6, 1.95), [单路 1 至 4 步\ #small[求值数降数十倍]], sc: green-s, fc: green-f)

  line((3.7, 1.18), (4.3, 1.18), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((8.2, 1.18), (8.8, 1.18), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((12.5, 1.18), (13.1, 1.18), stroke: 0.85pt + green-s, mark: arrow(green-s))
})
