#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((8.6, 7.25), anchor: "center", [分组交换单跳四维延迟构成与排队非线性发散])

  box(draw, (0.3, 5.15), (4.2, 6.75), small[首部解析查表\ 处理延迟 $d_"proc"$])
  line((4.22, 5.95), (4.78, 5.95), stroke: 0.85pt + ink, mark: arrow(ink))

  box(draw, (4.8, 5.15), (8.9, 6.75), small[输出缓冲等待\ 排队延迟 $d_"queue"$], hi: true)
  line((8.92, 5.95), (13.18, 5.95), stroke: 1.1pt + accent, mark: arrow(accent))
  content((11.05, 6.38), anchor: "center", small(text(fill: accent)[传输 $d_"trans" = L / R$]))
  content((11.05, 5.48), anchor: "center", small[传播 $d_"prop" = d / c$])

  box(draw, (13.2, 5.15), (17.1, 6.75), small[下一跳接收接口\ $"BDP" = R times "RTT"$])

  rect((0.3, 0.25), (17.1, 4.70), radius: 0.12, fill: grey.lighten(65%), stroke: 0.75pt + ink.lighten(25%))
  line((2.2, 1.05), (15.8, 1.05), stroke: 0.85pt + ink, mark: arrow(ink))
  line((2.2, 1.05), (2.2, 4.25), stroke: 0.85pt + ink, mark: arrow(ink))

  content((9.0, 0.55), anchor: "center", small[流量强度 $rho = (L a) / R$])
  content((1.25, 2.70), anchor: "center", small[$d_"queue"$])

  content((2.2, 0.80), anchor: "center", tiny[$0$])
  content((8.2, 0.80), anchor: "center", tiny[$0.5$])
  content((11.8, 0.80), anchor: "center", tiny[$0.8$])
  content((14.2, 0.80), anchor: "center", tiny(text(fill: bad)[$1.0$]))
  line((14.2, 1.05), (14.2, 4.20), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))

  bezier((2.25, 1.12), (10.6, 1.55), (6.0, 1.15), (8.8, 1.28), stroke: 1.25pt + accent)
  bezier((10.6, 1.55), (13.85, 4.15), (12.4, 1.85), (13.45, 2.85), stroke: 1.25pt + bad)

  box(draw, (3.4, 1.85), (8.6, 2.95), small[统计复用平稳区（$rho <= 0.5$）])
  box(draw, (9.0, 3.10), (13.5, 4.25), small[$rho -> 1$ 队列急剧攀升\ 缓冲耗尽触发尾部丢包], err: true)
})
