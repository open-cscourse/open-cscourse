// 4.2.2 流量控制与拥塞控制双窗口约束及 AIMD 对比 BBR 工作点图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 双窗口物理约束链路 (0 .. 6.92)
  rect((0, 0.10), (6.92, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.46, 5.55), anchor: "center", [*拥塞窗口与接收窗口的双重物理约束*])

  unit(draw, (0.18, 3.72), (2.22, 5.12),
    tiny[*发送端内核*\ 在途未确认字节\ 受双窗口共同约束\ `min(cwnd,rwnd)`],
    new: true)

  unit(draw, (2.52, 3.72), (4.46, 5.12),
    tiny[*瓶颈路由器*\ 多流共享队列\ *拥塞控制*估算\ 网络容量 `cwnd`],
    bg: warn.lighten(90%), c: warn)

  unit(draw, (4.76, 3.72), (6.74, 5.12),
    tiny[*接收端内核*\ 套接字接收缓冲\ *流量控制*回告\ 剩余空闲 `rwnd`],
    bg: okcol.lighten(88%), c: okcol)

  line((2.22, 4.45), (2.52, 4.45), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.46, 4.45), (4.76, 4.45), stroke: 0.85pt + ink, mark: arrow(ink))
  line((5.75, 3.72), (5.75, 3.36), (1.20, 3.36), (1.20, 3.72),
    stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"), mark: arrow(okcol))
  content((3.46, 3.16), anchor: "center", tiny(text(fill: okcol)[首部回告 `rwnd`（零窗口时发 1 字节持续探测）]))

  // 接收缓冲区解剖图
  content((3.46, 2.70), anchor: "center", tiny[*接收端套接字缓冲区总容量* $R_"buf"$ *切分*])
  unit(draw, (0.22, 1.82), (3.32, 2.48), tiny[已收妥待应用 `recv`\ 消费慢则积压增长], bg: purple.lighten(90%), c: purple)
  unit(draw, (3.32, 1.82), (6.70, 2.48), tiny[剩余空闲空间 `rwnd`\ 严禁发送方越界溢出], bg: okcol.lighten(88%), c: okcol)

  unit(draw, (0.22, 0.28), (6.70, 1.56),
    tiny[*两类窗口控制的正交职责*\
      流量控制保护*单个慢接收进程*的内核缓冲免遭溢出\
      拥塞控制保护*多流共享的路由器队列*免遭拥塞崩溃],
    bg: white, c: ink)

  // 右栏 AIMD 丢包锯齿与缓冲膨胀 vs BBR 最优工作点 (7.18 .. 14.18)
  rect((7.18, 0.10), (W, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.68, 5.55), anchor: "center", [*丢包反馈锯齿膨胀对比 BBR 带宽积锚定*])

  // 上半图 时间-在途量曲线对比
  let ox = 8.05
  let oy = 3.15
  line((ox, oy), (13.85, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.20), stroke: 0.8pt + ink, mark: arrow(ink))
  content((13.75, 2.94), anchor: "east", tiny[时间轮次 (RTT)])
  content((7.95, 5.06), anchor: "east", tiny[在途量])

  // BDP 基准线与深队列溢出线
  line((ox, 3.88), (13.45, 3.88), stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"))
  content((13.92, 3.88), anchor: "east", tiny(text(fill: okcol)[`BDP`]))
  line((ox, 4.88), (13.65, 4.88), stroke: (paint: warn, thickness: 0.75pt, dash: "dotted"))
  content((13.85, 5.04), anchor: "east", tiny(text(fill: warn)[深队列满丢包线]))

  // Reno AIMD 曲线
  line((ox, 3.24), (8.55, 3.45), (9.00, 3.92), (9.95, 4.88), (10.15, 3.98),
    (11.55, 4.88), (11.75, 3.98), (13.15, 4.88), (13.35, 3.98),
    stroke: 1.05pt + warn)
  content((10.85, 4.62), anchor: "center", tiny(text(fill: warn)[Reno 填满深队列锯齿]))

  // BBR 曲线
  line((ox, 3.26), (8.75, 4.00), (9.15, 3.86), (11.25, 3.90), (11.50, 4.14), (11.80, 3.88), (13.35, 3.89),
    stroke: 1.15pt + accent)
  content((10.45, 3.60), anchor: "center", tiny(text(fill: accent)[*BBR 锚定 BDP 步调发送*]))

  // 下半图 Kleinrock 工作点对比说明
  unit(draw, (7.35, 1.56), (14.00, 2.72),
    tiny[*缓冲膨胀（Bufferbloat）病灶*\
      深队列路由器下丢包算法须把队列灌满才获丢包信号\
      吞吐早在 `BDP` 封顶，多余在途包纯化作排队高延迟],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.35, 0.26), (14.00, 1.42),
    tiny[*BBR 模型驱动与 ECN 提前显式标记*\
      独立追踪最大带宽 $hat("BtlBw")$ 与最小传播往返 $hat("RTprop")$\
      控在途量贴近 $"BDP" = hat("BtlBw") times hat("RTprop")$ 兼得高吞吐低延迟],
    bg: accent.lighten(90%), c: accent)
})
