// 5.2.2 异步加速器计时陷阱与预热稳态统计采样规程图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.84

  // 上半部 异步发射计时陷阱与设备流事件正确计时
  rect((0, 3.42), (W, 6.68), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 6.40), anchor: "center", small[*一、异构加速器异步执行下的主机侧计时陷阱与设备流事件计时*])

  content((1.18, 5.50), anchor: "center", tiny[*CPU 主机线程*])
  content((1.18, 4.50), anchor: "center", tiny[*加速器计算流*])
  line((2.35, 5.50), (13.55, 5.50), stroke: (paint: ink.lighten(55%), thickness: 0.6pt, dash: "dashed"))
  line((2.35, 4.50), (13.55, 4.50), stroke: (paint: ink.lighten(55%), thickness: 0.6pt, dash: "dashed"))

  unit(draw, (2.52, 5.18), (4.30, 5.82), tiny[写入发射命令\ `8 us` 返回], bg: warn.lighten(88%), c: warn)
  unit(draw, (4.48, 5.18), (7.55, 5.82), tiny[继续执行后续 Python 代码], bg: white, c: ink.lighten(30%))
  unit(draw, (7.72, 5.18), (12.30, 5.82), tiny[若调用流同步则阻塞等待设备完成], bg: accent.lighten(92%), c: accent)

  line((3.41, 5.18), (4.48, 4.82), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (4.48, 4.18), (12.30, 4.82), tiny[*设备端真实执行矩阵乘核函数（`2400 us`）*], new: true, w: 0.9pt)

  circle((4.48, 4.18), radius: 0.08, fill: ok, stroke: ok)
  circle((12.30, 4.18), radius: 0.08, fill: ok, stroke: ok)

  line((2.52, 6.04), (4.30, 6.04), stroke: 0.95pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.6))
  content((4.52, 6.04), anchor: "west", tiny(text(fill: warn)[*误测区间*（仅包裹异步发射，测得入队开销 `8 us`）]))

  line((4.48, 3.84), (12.30, 3.84), stroke: 0.95pt + ok, mark: (start: "stealth", end: "stealth", fill: ok, scale: 0.6))
  content((8.39, 3.61), anchor: "center", tiny(text(fill: ok)[*正确区间*（起止设备流事件记录硬件时间戳，实测耗时 `2400 us`）]))

  // 下半部 预热丢弃与稳态鲁棒统计
  rect((0, 0.08), (W, 3.20), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 2.92), anchor: "center", small[*二、多轮测量的冷启动预热丢弃与稳态分位数汇报*])

  rect((0.30, 0.26), (4.85, 2.64), radius: 0.08, fill: warn.lighten(93%), stroke: 0.7pt + warn)
  content((2.58, 2.45), anchor: "center", tiny(text(fill: warn)[*预热丢弃阶段（前 3 轮不计入统计）*]))

  rect((5.10, 0.26), (13.55, 2.64), radius: 0.08, fill: accent.lighten(93%), stroke: 0.7pt + accent)
  content((9.32, 2.45), anchor: "center", tiny(text(fill: accent)[*稳态采样阶段（芯片频率与缓存达到热平衡）*]))

  let y_base = 0.98
  line((0.52, y_base), (12.05, y_base), stroke: 0.7pt + ink)

  let bars = (
    (1.10, 1.12, [6800], [第 1 轮\ 编译缺页], warn),
    (2.58, 0.74, [3500], [第 2 轮\ 缓存冷启], warn),
    (4.06, 0.54, [2600], [第 3 轮\ 频率爬升], warn),
    (5.78, 0.44, [2405], [样本 1], accent),
    (6.88, 0.43, [2398], [样本 2], accent),
    (7.98, 0.44, [2402], [样本 3], accent),
    (9.08, 0.84, [3180], [中断毛刺], warn.lighten(15%)),
    (10.18, 0.43, [2396], [样本 5], accent),
    (11.28, 0.44, [2401], [样本 6], accent),
  )

  for (bx, bh, top_t, bot_t, bc) in bars {
    rect((bx - 0.32, y_base), (bx + 0.32, y_base + bh), fill: bc.lighten(65%), stroke: 0.75pt + bc)
    content((bx, y_base + bh + 0.14), anchor: "center", tiny[#top_t])
    content((bx, 0.60), anchor: "center", align(center, tiny[#bot_t]))
  }

  line((5.32, y_base + 0.44), (11.95, y_base + 0.44), stroke: (paint: ok, thickness: 0.85pt, dash: "dashed"))
  content((12.78, 1.42), anchor: "center", align(center, tiny(text(fill: ok)[*中位数*\ `2401 us`\ 抗毛刺拉偏])))
})
