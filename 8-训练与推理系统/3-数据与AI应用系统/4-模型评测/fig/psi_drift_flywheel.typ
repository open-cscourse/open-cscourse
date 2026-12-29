// 线上语义分桶群体稳定性指数漂移检测与脱敏双路回流飞轮
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上排：线上 PSI 漂移监测
  rbox(draw, (0.2, 3.3), (5.3, 5.1), [线上请求语义嵌入\ 投影至 $K$ 个基准分桶], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (6.1, 3.3), (11.2, 5.1), [计算分桶散度 PSI\ 合规桶 5% 跃至 20%], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (12.0, 3.3), (17.1, 5.1), [PSI = 0.3012 >= 0.25\ 告警锁定高漂移分桶], fill: orange-f, stroke-col: orange-s)

  line((5.3, 4.2), (6.1, 4.2), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((11.2, 4.2), (12.0, 4.2), stroke: 0.9pt + orange-s, mark: arr(orange-s))

  // 下排：隐私脱敏与双路资产沉淀
  rbox(draw, (12.0, 0.7), (17.1, 2.5), [隐私脱敏与凭据擦除\ 剥离检索做根因归因], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (6.1, 0.7), (11.2, 2.5), [抽提最小可复现用例\ 扩充离线回归测试集], fill: green-f, stroke-col: green-s)
  rbox(draw, (0.2, 0.7), (5.3, 2.5), [构造正负对齐示范\ 回流后训练数据池], fill: green-f, stroke-col: green-s)

  line((14.55, 3.3), (14.55, 2.5), stroke: 0.9pt + gray-s, mark: arr(gray-s))
  line((12.0, 1.6), (11.2, 1.6), stroke: 0.9pt + green-s, mark: arr(green-s))
  line((6.1, 1.6), (5.3, 1.6), stroke: 0.9pt + green-s, mark: arr(green-s))
})
