// 3.5.2 图6：IOMMU 设备侧地址转换、越界 DMA 隔离与用户态安全直通
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 5.7), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.3, 5.35), anchor: "center", small[IOMMU 设备级地址转换、连续 IOVA 映射与越界 DMA 拦截])

  // 顶层：合法外设与越界外设
  box_node(draw, (0.50, 3.98), (7.85, 4.98),
    tiny[授权直通网卡（`ID = nic0`）\ 合法读请求 `IOVA = 0x10180`],
    bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (8.75, 3.98), (16.10, 4.98),
    tiny[恶意或故障外设（`ID = evil_usb`）\ 越界读内核 `IOVA = 0x0000`],
    bg: bad.lighten(90%), c: bad)

  // 中层：IOMMU 硬件拦截层
  rect((0.50, 1.98), (16.10, 3.50), radius: 0.12, fill: accent.lighten(93%), stroke: 0.9pt + accent)
  content((8.30, 3.25), anchor: "center", tiny(text(fill: accent)[IOMMU / SMMU 根端口硬件拦截层（校验不可伪造 BDF / StreamID）]))

  box_node(draw, (0.85, 2.15), (5.55, 2.98),
    tiny[设备上下文表\ 按 ID 定位页表], bg: white, c: accent)
  box_node(draw, (5.95, 2.15), (10.65, 2.98),
    tiny[IOTLB 地址快表\ 缓存热页映射], bg: white, c: accent)
  box_node(draw, (11.05, 2.15), (15.75, 2.98),
    tiny[独立 I/O 页表\ `IOVA -> PA` 与权限], bg: white, c: accent)

  line((4.17, 3.95), (4.17, 3.53), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((12.42, 3.95), (12.42, 3.53), stroke: 0.9pt + bad, mark: arrow(bad))

  // 底层：DRAM 物理页分区
  box_node(draw, (0.50, 0.32), (7.85, 1.32),
    tiny[用户态授权物理页（`PA = 0x9180`）\ 安全零拷贝直达主存],
    bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (8.75, 0.32), (16.10, 1.32),
    tiny[内核代码与密钥页（`PA = 0x0000`）\ 无页表映射，硬件隔离保护],
    bg: bad.lighten(92%), c: bad)

  line((4.17, 1.95), (4.17, 1.35), stroke: 0.95pt + okcol, mark: arrow(okcol))
  content((5.45, 1.65), anchor: "center", tiny(text(fill: okcol)[核验放行]))

  line((12.42, 1.95), (12.42, 1.65), stroke: 0.95pt + bad)
  content((12.42, 1.50), anchor: "center", tiny(text(fill: bad)[✕ 丢弃事务并报页故障]))
})
