// 跨越离线到生产鸿沟的四级渐进上线防线
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  rbox(draw, (0.3, 3.3), (8.2, 5.1), [第一级 离线历史坏例回归门禁\ 客诉与格式崩溃红线用例零退化], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (9.1, 3.3), (17.0, 5.1), [第二级 影子流量异步双写回放\ 零用户风险压测尾延迟与量化引擎], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.1, 0.7), (17.0, 2.5), [第三级 金丝雀阶梯灰度与熔断\ 1% 至 50% 渐进切流并支持秒级回退], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (0.3, 0.7), (8.2, 2.5), [第四级 隐式信号在线 A/B 实验\ 核验重新生成率、打断率与采纳率], fill: green-f, stroke-col: green-s)

  line((8.2, 4.2), (9.1, 4.2), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((13.05, 3.3), (13.05, 2.5), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((9.1, 1.6), (8.2, 1.6), stroke: 0.9pt + green-s, mark: arr(green-s))
})
