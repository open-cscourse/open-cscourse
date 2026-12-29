#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 4.10), (5.5, 6.60),
    [内核 TCP/IP 协议栈\ 单次处理 64 KiB 大段\ 摊薄每包锁与路由开销],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((5.60, 5.85), (12.10, 5.85), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.85, 6.20), anchor: "center", small(text(fill: accent)[发送端 TSO 递交超大段]))

  line((12.10, 4.85), (5.60, 4.85), stroke: 0.9pt + ink, mark: arrow(ink))
  content((8.85, 4.45), anchor: "center", small[接收端 GRO 合并同流帧])

  node(draw, (12.2, 4.10), (17.8, 6.60),
    [高速网卡硬件引擎\ 按 1500 B MTU 切帧\ 硬件补齐序号与校验和],
    fill-c: soft, stroke-c: ink)

  line((0.0, 3.50), (17.8, 3.50), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  node(draw, (0.0, 0.0), (8.4, 2.95),
    [传统 `read` + `write` 发送文件\ 页缓存拷入用户态再拷回套接字\ 4 次特权切换 + 2 次 CPU 拷贝],
    fill-c: bad.lighten(92%), stroke-c: bad)

  line((8.50, 1.48), (9.30, 1.48), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (9.4, 0.0), (17.8, 2.95),
    [`sendfile` + 分散聚集 DMA\ 套接字仅记录页缓存位置与长度\ 2 次切换 + 0 次 CPU 内存拷贝],
    fill-c: accent.lighten(90%), stroke-c: accent)
})
