// Microbenchmark warmup discard, steady frequency window, and robust quantile reporting.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.10, 5.45), (5.00, 6.65), tiny[锁定调频策略\ 关闭调试探针], bg: panel, c: ink)
  line((5.00, 6.05), (5.75, 6.05), stroke: 0.85pt + accent, mark: arrow(accent))
  box_node(draw, (5.75, 5.45), (10.65, 6.65), tiny[预热迭代丢弃\ 消除缺页与冷缓存], bg: bad.lighten(92%), c: bad)
  line((10.65, 6.05), (11.40, 6.05), stroke: 0.85pt + accent, mark: arrow(accent))
  box_node(draw, (11.40, 5.45), (16.50, 6.65), tiny[设备流事件打点\ 汇报中位数与四分位距], bg: accent.lighten(88%), c: accent)

  rect((0.10, 0.20), (5.55, 5.00), radius: 0.14, fill: bad.lighten(95%), stroke: 0.75pt + bad)
  content((2.82, 4.62), anchor: "center", tiny(text(fill: bad)[预热丢弃区（单位 us）]))

  rect((5.85, 0.20), (16.50, 5.00), radius: 0.14, fill: accent.lighten(95%), stroke: 0.75pt + accent)
  content((11.18, 4.62), anchor: "center", tiny(text(fill: accent)[热稳态采样区（单位 us）]))

  let yb = 1.10
  line((0.40, yb), (12.95, yb), stroke: 0.75pt + ink)

  let bars = (
    (1.15, 2.75, "6800", "缺页", bad),
    (2.82, 1.75, "3500", "冷缓存", bad),
    (4.50, 1.32, "2600", "爬频", bad),
    (6.65, 1.12, "2405", "轮 4", accent),
    (7.85, 1.10, "2398", "轮 5", accent),
    (9.05, 1.12, "2402", "轮 6", accent),
    (10.25, 1.85, "3180", "毛刺", bad),
    (11.45, 1.10, "2396", "轮 8", accent),
    (12.60, 1.12, "2401", "轮 9", accent),
  )

  for (bx, bh, top_t, bot_t, bc) in bars {
    rect((bx - 0.38, yb), (bx + 0.38, yb + bh), fill: bc.lighten(68%), stroke: 0.75pt + bc)
    content((bx, yb + bh + 0.25), anchor: "center", tiny[#top_t])
    content((bx, 0.65), anchor: "center", tiny[#bot_t])
  }

  line((6.10, yb + 1.12), (13.05, yb + 1.12), stroke: (paint: ok, thickness: 0.9pt, dash: "dashed"))
  box_node(draw, (13.25, 1.45), (16.25, 3.85),
    tiny(text(fill: ok)[中位数 2401.5\ 四分位距 5.5\ 均值偏高 2530.3]),
    bg: white, c: ok)
})
