#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 2.05), (4.4, 4.75),
    [网卡 DMA 接收环\ 原始帧写入物理页\ 尚未分配 `sk_buff`],
    fill-c: soft, stroke-c: ink)

  line((4.48, 3.40), (5.32, 3.40), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (5.4, 5.55), (10.8, 6.85),
    [受限 C / eBPF 安全字节码],
    fill-c: white, stroke-c: ink)

  line((8.1, 5.50), (8.1, 4.95), stroke: 0.85pt + ink, mark: arrow(ink))

  node(draw, (5.4, 1.85), (10.8, 4.90),
    [驱动最早钩子 XDP\ 内核验证器静态审查\ JIT 编译原生机器码\ 单包约 90 周期],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (12.1, 5.45), (17.8, 6.85),
    [`XDP_DROP` 原地丢弃\ 线速抗洪泛（33 Mpps/核）],
    fill-c: bad.lighten(92%), stroke-c: bad)

  node(draw, (12.1, 3.65), (17.8, 5.05),
    [`XDP_TX` 改首部原口弹回\ 四层线速负载均衡转发],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (12.1, 1.85), (17.8, 3.25),
    [`XDP_REDIRECT` / `AF_XDP`\ 跨网卡或零拷贝送用户态],
    fill-c: white, stroke-c: accent)

  node(draw, (12.1, 0.05), (17.8, 1.45),
    [`XDP_PASS` 交还内核栈\ 组装 `sk_buff` 走 TCP/IP],
    fill-c: soft, stroke-c: ink)

  for y_dst in (6.15, 4.35, 2.55, 0.75) {
    line((10.85, 3.40), (12.05, y_dst), stroke: 0.85pt + accent, mark: arrow(accent))
  }
})
