// 第 2 步：时间片从 0.5 毫秒扫到 50 毫秒。蓝线是四个等长任务里最坏的一次等待，
// 它恰好是三个时间片；灰线是切换开销占处理器时间的比例，按 4.1.6 测得的 1.6 微秒算。
// 数据由 ../code/sim.c 的 equal 负载给出。
#import "common.typ": *
#show: base
#let qs = (0.5, 1.0, 2.0, 4.0, 8.0, 50.0)
#let wait = (1.51, 3.01, 6.01, 12.01, 24.01, 150.01)
#let over = (0.320, 0.160, 0.080, 0.040, 0.020, 0.003)
#canvas(length: 1cm, {
  import draw: *
  let px(q) = 0.6 + (calc.log(q) / calc.log(10.0) + 0.301) * 2.1
  let py(v) = 0.45 + (calc.log(v) / calc.log(10.0) + 0.3) * 1.05
  let qy(v) = 0.45 + (calc.log(v) / calc.log(10.0) + 2.6) * 1.05
  line((0.6, 0.45), (5.4, 0.45), stroke: 0.7pt + ink)
  line((0.6, 0.45), (0.6, 3.5), stroke: 0.7pt + ink)
  for q in (0.5, 1, 2, 4, 8, 50) { content((px(q), 0.3), anchor: "north", small(str(q))) }
  content((3.0, 0.02), anchor: "north", small[时间片（毫秒，对数刻度）])
  content((0.5, 3.62), anchor: "west", small(text(fill: accent, [最坏等待（毫秒）])))
  content((5.4, 3.62), anchor: "east", small[切换开销占比])
  for i in range(qs.len() - 1) {
    line((px(qs.at(i)), py(wait.at(i))), (px(qs.at(i + 1)), py(wait.at(i + 1))), stroke: 1.2pt + accent)
    line((px(qs.at(i)), qy(over.at(i))), (px(qs.at(i + 1)), qy(over.at(i + 1))),
      stroke: (paint: luma(140), thickness: 1pt, dash: "dashed"))
  }
  for i in range(qs.len()) { circle((px(qs.at(i)), py(wait.at(i))), radius: 0.06, fill: accent, stroke: none) }
  content((px(0.5) + 0.1, py(1.51) - 0.1), anchor: "north-west", small[1.5 毫秒])
  content((px(50), py(150.01) + 0.1), anchor: "south-east", small[150 毫秒])
  content((px(0.5) + 0.1, qy(0.320) + 0.08), anchor: "south-west", small[0.32%])
  content((px(50), qy(0.003) - 0.08), anchor: "north-east", small[0.003%])
  line((px(2.1), 0.45), (px(2.1), 3.4), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((px(2.1) + 0.08, 2.45), anchor: "north-west", small(text(fill: warn, [本机内核的\ 2.1 毫秒])))
})
