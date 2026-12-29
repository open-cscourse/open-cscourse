#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 5.85), (9.8, 7.35),
    [多队列网卡 RSS 哈希与 DMA 写环\ 五元组分流，帧直写接收环],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((4.9, 5.82), (4.9, 5.18), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.15, 5.50), anchor: "west", small(text(fill: accent)[硬中断后即屏蔽]))

  node(draw, (0.0, 3.65), (9.8, 5.15),
    [NAPI 软中断轮询（`budget = 64`）\ 批量取帧，排空后重开中断],
    fill-c: white, stroke-c: accent)

  line((4.9, 3.62), (4.9, 3.08), stroke: 0.85pt + ink, mark: arrow(ink))

  node(draw, (0.0, 1.75), (9.8, 3.05),
    [分配 `sk_buff` 与 TCP/IP 协议栈\ 路由过滤、锁校验与按序重组],
    fill-c: white, stroke-c: ink)

  line((4.9, 1.72), (4.9, 1.28), stroke: 0.85pt + bad, mark: arrow(bad))

  node(draw, (0.0, 0.0), (9.8, 1.25),
    [系统调用陷入与用户态内存拷贝\ 拷入应用缓冲并唤醒进程],
    fill-c: bad.lighten(92%), stroke-c: bad)

  line((10.3, 0.0), (10.3, 7.35), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  node(draw, (10.8, 5.85), (17.8, 7.35),
    [空闲态：硬中断开启\ 首帧即刻唤醒软中断],
    fill-c: white, stroke-c: accent)

  line((13.3, 5.80), (13.3, 5.05), stroke: 0.85pt + accent, mark: arrow(accent))
  content((13.1, 5.42), anchor: "east", small[关中断])
  line((15.3, 5.05), (15.3, 5.80), stroke: 0.85pt + ink, mark: arrow(ink))
  content((15.5, 5.42), anchor: "west", small[排空开])

  node(draw, (10.8, 3.50), (17.8, 5.00),
    [满载态：硬中断屏蔽\ 批量轮询根除活锁],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (10.8, 0.0), (17.8, 3.05),
    [100 Gb/s 小包周期墙\ 148.81 Mpps（6.72 ns）\ 3 GHz 预算 20 周期/包\ 内核耗 ~2400 周期/包],
    fill-c: bad.lighten(92%), stroke-c: bad)
})
