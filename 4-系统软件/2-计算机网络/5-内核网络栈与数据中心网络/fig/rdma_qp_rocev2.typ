#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 4.20), (4.4, 6.80),
    [源端用户态进程\ 钉住内存区 MR\ 队列对 SQ / RQ + CQ\ 写 WQE 敲门铃],
    fill-c: white, stroke-c: accent)

  node(draw, (4.9, 4.20), (9.3, 6.80),
    [远端用户态主存\ 已注册 MR 与 `rkey`\ 单边直通内存\ 远端 CPU 零参与],
    fill-c: white, stroke-c: ink)

  line((2.20, 4.15), (2.20, 2.95), stroke: 0.9pt + accent, mark: arrow(accent))
  line((7.10, 2.95), (7.10, 4.15), stroke: 0.95pt + bad, mark: arrow(bad))

  node(draw, (0.0, 0.20), (4.4, 2.90),
    [源端智能网卡 RNIC\ 硬件卸载传输层\ 分段保序与重传],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (4.9, 0.20), (9.3, 2.90),
    [远端智能网卡 RNIC\ 硬件查表核验\ `rkey` 与边界],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((4.45, 1.55), (4.85, 1.55), stroke: 0.95pt + accent, mark: arrow(accent))

  line((9.70, 0.10), (9.70, 6.90), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  node(draw, (10.1, 5.20), (18.0, 6.80),
    [RoCEv2 跨子网封装（UDP 4791）\ 硬件按序重传忌丢包，需无损网],
    fill-c: soft, stroke-c: ink)

  node(draw, (10.1, 2.65), (18.0, 4.85),
    [主力：浅水位 ECN + DCQCN\ 超浅阈值标 CE，回发 CNP\ 源网卡提前降速稳住浅队列],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (10.1, 0.20), (18.0, 2.30),
    [兜底：高水位 802.1Qbb PFC\ 临满发 PAUSE 冻结无损队列\ 守零丢包并防拥塞树死锁],
    fill-c: bad.lighten(92%), stroke-c: bad)
})
