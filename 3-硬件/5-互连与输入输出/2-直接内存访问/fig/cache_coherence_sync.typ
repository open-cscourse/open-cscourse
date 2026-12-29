// 3.5.2 图5：非一致性 DMA 脏缓存竞态显式同步对比硬件一致性互连窥探
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：非一致性平台与显式刷洗作废 (0 .. 8.3)
  rect((0, 0), (8.3, 5.6), radius: 0.14, fill: bad.lighten(96%), stroke: 0.7pt + bad.lighten(35%))
  content((4.15, 5.25), anchor: "center", small(text(fill: bad)[非一致性通路与软件刷洗作废]))

  box_node(draw, (0.30, 3.80), (2.25, 4.82), tiny[CPU 核\ 缓存读写], bg: white, c: ink)
  box_node(draw, (2.65, 3.80), (5.45, 4.82), tiny[私有写回缓存\ 脏行与旧副本], bg: bad.lighten(88%), c: bad)
  box_node(draw, (5.85, 3.80), (8.00, 4.82), tiny[DRAM 主存], bg: white, c: accent)
  line((2.28, 4.31), (2.62, 4.31), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((5.48, 4.31), (5.82, 4.31), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))

  box_node(draw, (5.55, 2.65), (8.00, 3.40), tiny[DMA 绕过缓存], new: true)
  line((6.92, 3.77), (6.92, 3.43), stroke: 0.9pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.68))
  content((2.80, 3.02), anchor: "center", tiny(text(fill: bad)[主存与缓存视图不一致]))

  box_node(draw, (0.30, 1.48), (8.00, 2.38),
    tiny[发送前：敲门铃前执行 `Clean` 刷回脏行],
    bg: white, c: okcol)
  box_node(draw, (0.30, 0.35), (8.00, 1.25),
    tiny[接收后：读缓冲前执行 `Invalidate` 作废旧行],
    bg: white, c: okcol)

  // 右栏：硬件一致性窥探与末级缓存直注 (8.7 .. 16.6)
  rect((8.7, 0), (16.6, 5.6), radius: 0.14, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(35%))
  content((12.65, 5.25), anchor: "center", small(text(fill: accent)[硬件一致性窥探与 DDIO 直注]))

  box_node(draw, (9.05, 3.80), (12.40, 4.82), tiny[多核私有缓存\ 目录窥探同步], bg: white, c: ink)
  box_node(draw, (12.90, 3.80), (16.25, 4.82), tiny[高速网卡 / NVMe\ PCIe 或 CXL], new: true)

  box_node(draw, (9.05, 2.05), (16.25, 3.25),
    tiny[一致性互连目录与共享末级缓存（LLC）\ DDIO 将收包直接注入 LLC，免走 DRAM],
    bg: okcol.lighten(90%), c: okcol)

  line((10.72, 3.77), (10.72, 3.28), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  line((14.57, 3.77), (14.57, 3.28), stroke: 0.9pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.68))

  box_node(draw, (9.05, 0.35), (16.25, 1.50),
    tiny[DRAM 承接溢出行或 `No-Snoop` 大流\ 免除驱动逐包刷缓存开销],
    bg: white, c: accent)
  line((12.65, 2.02), (12.65, 1.53), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
})
