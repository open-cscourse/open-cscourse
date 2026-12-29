#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 4.30), (7.6, 6.20),
    [大片空闲共享缓冲余量\ 留作吸收多对一扇入微突发],
    fill-c: white, stroke-c: ink)

  node(draw, (0.0, 2.15), (7.6, 4.05),
    [队列越过极浅阈值 K（标 ECN CE）\ 仅积压几十包，排队延迟数微秒],
    fill-c: bad.lighten(92%), stroke-c: bad)

  node(draw, (0.0, 0.0), (7.6, 1.90),
    [常态浅队列工作区（队列 <= K）\ 保持出端口 100% 满载不排空],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((7.68, 3.10), (8.42, 3.10), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (8.5, 4.30), (17.8, 6.20),
    [传统 TCP 二值反应困境\ 等丢包才粗暴减半 cwnd / 2，深队列与掉速两难],
    fill-c: bad.lighten(92%), stroke-c: bad)

  node(draw, (8.5, 2.15), (17.8, 4.05),
    [DCTCP 多比特拥塞程度估计\ 统计 CE 占比 F，平滑更新 $alpha <- (1 - g) alpha + g F$],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((13.15, 2.10), (13.15, 1.75), stroke: 0.85pt + accent, mark: arrow(accent))

  node(draw, (8.5, 0.0), (17.8, 1.70),
    [按比例平滑缩放窗口 $"cwnd" <- "cwnd"(1 - alpha / 2)$\ 轻拥塞微调几个百分点，重拥塞快速减半退避],
    fill-c: white, stroke-c: accent)
})
