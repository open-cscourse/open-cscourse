// 动态时间窗抗污染截取与隔离沙箱执行验证
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上排：时间窗因果抗污染
  rbox(draw, (0.2, 3.5), (5.3, 5.2), [历史公开赛题\ $t_("pub") <= t_("model")$\ 潜在语料污染剔除], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (6.1, 3.5), (11.3, 5.2), [新近原创竞赛题\ $t_("pub") > t_("model")$\ 训练截止后新发布], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (12.1, 3.5), (17.2, 5.2), [零泄漏评测窗口\ 阻断背诵与刷榜], fill: green-f, stroke-col: green-s)

  line((11.3, 4.35), (12.1, 4.35), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 下排：沙箱单测与无偏 pass@k
  rbox(draw, (12.1, 0.7), (17.2, 2.4), [正温度独立采样\ 生成 $n$ 条候选解], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (6.1, 0.7), (11.3, 2.4), [隔离 CPU 沙箱\ 运行隐藏单元测试], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (0.2, 0.7), (5.3, 2.4), [命中 $c$ 次正确解\ 超几何无偏 pass\@k], fill: green-f, stroke-col: green-s)

  line((14.65, 3.5), (14.65, 2.4), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((12.1, 1.55), (11.3, 1.55), stroke: 0.9pt + gray-s, mark: arr(gray-s))
  line((6.1, 1.55), (5.3, 1.55), stroke: 0.9pt + green-s, mark: arr(green-s))
})
