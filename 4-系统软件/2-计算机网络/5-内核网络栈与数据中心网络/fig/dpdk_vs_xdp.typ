// 传统内核网络栈、DPDK 用户态内核旁路与 eBPF/XDP 驱动早钩子快路径架构对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.46
  let gap = 0.41

  // 左列 传统内核网络栈
  let x0 = 0.0
  rect((x0, 0.10), (x0 + cw, 6.40), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((x0 + cw / 2, 6.08), anchor: "center", text(fill: warn)[*传统内核协议栈*])

  unit(draw, (x0 + 0.22, 4.78), (x0 + cw - 0.22, 5.72),
    tiny[*用户态套接字应用*\ `recv` / `send` 系统调用\ 触发特权级切换与拷贝],
    bg: white, c: warn, w: 0.80pt)

  draw.line((x0 + cw / 2, 4.75), (x0 + cw / 2, 4.22), stroke: 0.85pt + warn, mark: arrow(warn))
  content((x0 + cw / 2 + 0.12, 4.48), anchor: "west", tiny(text(fill: warn)[拷贝过界]))

  unit(draw, (x0 + 0.22, 2.52), (x0 + cw - 0.22, 4.18),
    tiny[*内核 TCP/IP 协议栈*\ 组装 `sk_buff` 元数据\ 路由、过滤与滑动窗口\ 每包耗费两千余周期],
    bg: white, c: ink, w: 0.80pt)

  draw.line((x0 + cw / 2, 1.98), (x0 + cw / 2, 2.48), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (x0 + 0.22, 0.32), (x0 + cw - 0.22, 1.94),
    tiny[*内核网卡驱动 + NIC*\ DMA 写内核环形队列\ MSI-X 中断转 NAPI\ 单核约 `1`–`2 Mpps`],
    bg: grey.lighten(30%), c: ink, w: 0.80pt)

  // 中列 DPDK 纯用户态内核旁路
  let x1 = cw + gap
  rect((x1, 0.10), (x1 + cw, 6.40), radius: 0.12, stroke: 0.90pt + accent, fill: accent.lighten(95%))
  content((x1 + cw / 2, 6.08), anchor: "center", text(fill: accent)[*DPDK 用户态旁路*])

  unit(draw, (x1 + 0.22, 3.80), (x1 + cw - 0.22, 5.72),
    tiny[*用户态应用 + PMD 驱动*\ 独占绑核死循环忙等轮询\ 零硬软中断与零切换\ `rte_ring` 无锁队列传指针\ `2M/1G` 大页消除 TLB 缺失],
    new: true, w: 0.88pt)

  unit(draw, (x1 + 0.22, 2.38), (x1 + cw - 0.22, 3.45),
    tiny[*内核控制面仅做初始化*\ `VFIO` 配合硬件 `IOMMU`\ 安全映射寄存器与大页],
    bg: white, c: ink, w: 0.75pt)

  draw.line((x1 + 0.75, 1.98), (x1 + 0.75, 3.76), stroke: 0.95pt + accent, mark: arrow(accent))
  content((x1 + 0.88, 2.16), anchor: "west", tiny(text(fill: accent)[零拷贝直达用户态]))

  unit(draw, (x1 + 0.22, 0.32), (x1 + cw - 0.22, 1.94),
    tiny[*多队列高速网卡 NIC*\ DMA 直写用户态 `mempool`\ 彻底绕开内核数据面\ 单核达 `20+ Mpps`],
    new: true, w: 0.85pt)

  // 右列 eBPF / XDP 内核可编程快路径
  let x2 = 2 * (cw + gap)
  rect((x2, 0.10), (x2 + cw, 6.40), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((x2 + cw / 2, 6.08), anchor: "center", [*eBPF / XDP 快路径*])

  unit(draw, (x2 + 0.22, 4.78), (x2 + cw - 0.22, 5.72),
    tiny[*常规套接字或 `AF_XDP`*\ 正常业务复用内核协议栈\ 或经零拷贝环直送用户态],
    bg: white, c: ink, w: 0.80pt)

  draw.line((x2 + cw / 2, 4.22), (x2 + cw / 2, 4.75), stroke: 0.82pt + ink, mark: arrow(ink))

  unit(draw, (x2 + 0.22, 2.98), (x2 + cw - 0.22, 4.18),
    tiny[*内核 `sk_buff` 与协议栈*\ 仅处理 `XDP_PASS` 放行包\ 保留完整路由与运维生态],
    bg: white, c: ink, w: 0.78pt)

  draw.line((x2 + cw / 2, 2.52), (x2 + cw / 2, 2.95), stroke: 0.85pt + accent, mark: arrow(accent))
  content((x2 + cw / 2 + 0.12, 2.73), anchor: "west", tiny(text(fill: accent)[`XDP_PASS`]))

  unit(draw, (x2 + 0.22, 0.32), (x2 + cw - 0.22, 2.48),
    tiny[*网卡驱动最早钩子 XDP*\ *分配 `sk_buff` 之前执行*\ 验证器静态审查 + JIT 编译\ `XDP_DROP` 防 DDoS 攻击\ `XDP_TX` 四层线速负载均衡\ 单核丢包达 `30+ Mpps`],
    new: true, w: 0.88pt)
})
