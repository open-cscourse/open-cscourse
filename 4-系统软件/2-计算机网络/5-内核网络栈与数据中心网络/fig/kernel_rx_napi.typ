// Linux 内核网络收包通路、NAPI 中断转轮询与 100G 线速 CPU 周期开销分解图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏 Linux 内核收包五步数据通路
  rect((0, 0.10), (7.55, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.77, 6.12), anchor: "center", [*Linux 内核网络收包全链路数据通路*])

  unit(draw, (0.28, 4.82), (7.28, 5.75),
    tiny[*1. 多队列网卡（NIC）与 RSS 五元组哈希 + DMA 写环*\
      校验帧尾 CRC，按五元组哈希选 RX 队列，DMA 直写主存接收环],
    new: true, w: 0.85pt)

  line((3.77, 4.82), (3.77, 4.44), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.92, 4.63), anchor: "west", tiny(text(fill: accent)[MSI-X 硬中断（随即屏蔽本队列中断）]))

  unit(draw, (0.28, 3.50), (7.28, 4.42),
    tiny[*2. NAPI 软中断轮询（`NET_RX_SOFTIRQ`，`budget=64`）*\
      高负载下批量拉取描述符免除中断活锁，排空队列后再重开硬中断],
    bg: white, c: accent, w: 0.85pt)

  line((3.77, 3.50), (3.77, 3.12), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0.28, 2.18), (7.28, 3.10),
    tiny[*3. 分配组装 `sk_buff` 元数据与 GRO 通用接收聚合*\
      动态分配二百余字节控制结构，将同流相邻分段合并以摊薄栈遍历],
    bg: white, c: ink, w: 0.80pt)

  line((3.77, 2.18), (3.77, 1.80), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0.28, 0.30), (7.28, 1.78),
    tiny[*4. 内核 IP/TCP 协议栈处理与系统调用拷贝唤醒*\
      穿过 Netfilter 过滤、路由查表、TCP 按序重组与确认状态机\
      用户线程调 `recv` 陷入内核，将数据拷入用户缓冲区并唤醒进程],
    bg: warn.lighten(92%), c: warn, w: 0.82pt)

  // 右栏 NAPI 状态切换与 100G 线速小包 CPU 周期墙
  rect((7.80, 0.10), (W, 6.45), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((11.00, 6.12), anchor: "center", text(fill: warn)[*NAPI 状态机与 100G 线速 CPU 周期墙*])

  unit(draw, (8.05, 4.48), (10.70, 5.75),
    tiny[*空闲与低负载*\ 硬中断开启态\ 首包到达即刻触发\ 保障微秒级响应],
    bg: white, c: accent, w: 0.80pt)

  unit(draw, (11.30, 4.48), (13.95, 5.75),
    tiny[*突发高负载*\ 硬中断屏蔽态\ 软中断按配额轮询\ 根除中断活锁],
    new: true, w: 0.85pt)

  line((10.73, 5.32), (11.27, 5.32), stroke: 0.82pt + accent, mark: arrow(accent))
  content((11.00, 5.54), anchor: "center", tiny[关中断])
  line((11.27, 4.86), (10.73, 4.86), stroke: 0.82pt + ink, mark: arrow(ink))
  content((11.00, 4.63), anchor: "center", tiny[排空重开])

  unit(draw, (8.05, 2.75), (13.95, 4.22),
    tiny[*100 Gbps 满载 64B 最小帧（含线路开销 84B）预算*\
      包率高达 `148.81 Mpps`（400G 达 `595.24 Mpps`）\
      每包平均时间预算仅 `6.72 ns`（3 GHz 核约 `20` 个周期）],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (8.05, 0.30), (13.95, 2.50),
    tiny[*内核通用路径每包约 `2000`–`3000` 周期四项开销*\
      1. `sk_buff` 动态内存分配、初始化与回收释放\
      2. Netfilter 钩子、路由查找与 TCP 状态机锁开销\
      3. 内核页向用户态缓冲区拷贝及各级数据缓存未命中\
      4. 系统调用特权级切换与页表 TLB 刷新（单核仅 `~1.25 Mpps`）],
    bg: white, c: ink, w: 0.80pt)
})
