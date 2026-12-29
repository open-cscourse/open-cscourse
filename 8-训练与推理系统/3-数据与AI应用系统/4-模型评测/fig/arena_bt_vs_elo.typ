// 双盲竞技场布拉德利-特里全局极大似然与增量在线 Elo 对比
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  rbox(draw, (0.0, 1.5), (4.4, 4.3), [双盲成对投票\ $M$ 场胜负日志\ 冻结权重快照], fill: blue-f, stroke-col: blue-s)

  // 上路：增量在线 Elo
  rbox(draw, (5.4, 3.2), (11.0, 5.0), [增量在线 Elo 更新\ 按到达顺序逐步局部修正], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (11.8, 3.2), (17.3, 5.0), [近场对局隐式权重偏高\ 逆序重放漂移 228.6 分], fill: orange-f, stroke-col: orange-s)

  // 下路：布拉德利-特里全局 MLE
  rbox(draw, (5.4, 0.8), (11.0, 2.6), [布拉德利-特里全局拟合\ 联立凹对数似然牛顿求解], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.8, 0.8), (17.3, 2.6), [严格顺序不变唯一最优解\ 自助重采样附 95% 置信带], fill: green-f, stroke-col: green-s)

  line((4.4, 3.5), (5.4, 4.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((11.0, 4.1), (11.8, 4.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((4.4, 2.3), (5.4, 1.7), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((11.0, 1.7), (11.8, 1.7), stroke: 0.9pt + green-s, mark: arr(green-s))
})
