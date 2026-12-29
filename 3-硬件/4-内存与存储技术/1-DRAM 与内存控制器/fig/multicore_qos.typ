// 多核争用行命中饥饿与异构 QoS 公平调度。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：多核共享存储体下的行命中插队饥饿
  rect((0, 0.2), (8.3, 6.6), radius: 0.16, stroke: 0.85pt + bad, fill: bad.lighten(96%))
  content((4.15, 6.18), anchor: "center", text(fill: bad, weight: "bold")[FR-FCFS 多核饥饿机理])

  unit(draw, (0.4, 4.35), (7.9, 5.68),
    small[流式核甲：连发 21 笔 Row 0\ 占住行缓冲，持续命中插队],
    bg: white, c: bad)

  unit(draw, (0.4, 2.75), (7.9, 4.05),
    small[敏感核乙：发单笔 Row 9\ 因行冲突排在命中流之后],
    bg: bad.lighten(91%), c: bad)

  line((4.15, 2.75), (4.15, 2.25), stroke: 0.85pt + bad, mark: arrow(bad))

  unit(draw, (0.4, 0.55), (7.9, 2.25),
    small[FR-FCFS 等待 139.0 周期\ `streak_cap=3` 降至 73.0 周期],
    bg: white, c: ink)

  // 右侧：三层服务质量（QoS）公平治理架构
  rect((8.8, 0.2), (17.6, 6.6), radius: 0.16, stroke: 0.85pt + okcol, fill: okcol.lighten(95%))
  content((13.2, 6.18), anchor: "center", text(fill: okcol, weight: "bold")[三层 QoS 公平治理架构])

  unit(draw, (9.2, 4.42), (17.2, 5.68),
    small[1. 并行感知批调度 PAR-BS\ 划批防饿死，多体协同保并行度],
    bg: white, c: okcol)

  unit(draw, (9.2, 2.52), (17.2, 4.05),
    small[2. 线程簇调度 TCM\ 敏感簇高优先，吞吐簇轮转洗牌],
    new: true)

  unit(draw, (9.2, 0.55), (17.2, 2.15),
    small[3. 硬件带宽分区 MBA / MPAM\ 令牌桶限流加存储体页着色],
    bg: white, c: ink)
})
