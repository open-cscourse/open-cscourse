// 3.5.2 绕过 CPU 私有缓存的双向陈旧数据隐患与 IOMMU 地址翻译隔离机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏：缓存一致性双向隐患与同步 (0 .. 6.85)
  rect((0, 0), (6.85, 6.15), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.42, 5.86), anchor: "center", small[*非一致性 DMA 双向陈旧数据隐患与同步*])

  unit(draw, (0.28, 4.68), (2.02, 5.48), tiny[*CPU 核心*\ 读写经缓存], bg: white, c: ink)
  unit(draw, (2.32, 4.68), (4.54, 5.48), tiny[*CPU 写回缓存*\ 驻留脏行与旧副本], bg: warn.lighten(90%), c: warn)
  unit(draw, (4.84, 4.68), (6.56, 5.48), tiny[*DRAM 主存*\ 物理页帧], bg: white, c: accent)
  line((2.04, 5.08), (2.30, 5.08), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((4.56, 5.08), (4.82, 5.08), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))

  unit(draw, (4.62, 3.54), (6.56, 4.24), tiny[*外设 DMA*\ 绕过缓存直访], new: true)
  line((5.70, 4.66), (5.70, 4.26), stroke: 0.9pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.68))
  content((2.38, 3.89), anchor: "center", tiny(text(fill: warn)[*绕过 CPU 私有缓存直访 DRAM*]))

  // 隐患一与隐患二对照框（3 行短句，零溢出）
  unit(draw, (0.28, 2.24), (6.56, 3.34),
    tiny[*发送隐患（CPU 到外设）*\ 脏行滞留缓存，DMA 从主存发走旧垃圾\ #text(fill: okcol)[*软件对策* 敲门铃前 `Clean` 刷回脏行]],
    bg: warn.lighten(94%), c: warn)

  unit(draw, (0.28, 1.00), (6.56, 2.10),
    tiny[*接收隐患（外设到 CPU）*\ 新包已写主存，CPU 仍命中缓存旧副本\ #text(fill: okcol)[*软件对策* 收包中断后 `Invalidate` 作废]],
    bg: warn.lighten(94%), c: warn)

  unit(draw, (0.28, 0.16), (6.56, 0.86),
    tiny(text(fill: accent)[*硬件一致性通路* PCIe 窥探、DDIO 直注末级缓存与 CXL]),
    new: true)

  // 右栏：IOMMU / SMMU 地址翻译与越界保护 (7.10 .. 14.20)
  rect((7.10, 0), (14.20, 6.15), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.65, 5.86), anchor: "center", small[*IOMMU / SMMU 设备地址翻译与隔离保护*])

  unit(draw, (7.32, 4.46), (10.35, 5.48),
    tiny[*网卡 / 用户态直通设备*\ `ID = nic0` 合法读请求\ `IOVA = 0x10180`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (10.85, 4.46), (13.98, 5.48),
    tiny[*故障或恶意热插拔外设*\ `ID = evil_usb` 企图越界\ 篡改内核 `IOVA = 0x0000`], bg: warn.lighten(90%), c: warn)

  // IOMMU 核心硬件框
  rect((7.32, 2.34), (13.98, 4.00), radius: 0.10, fill: accent.lighten(93%), stroke: 0.9pt + accent)
  content((10.65, 3.76), anchor: "center", tiny(text(fill: accent)[*输入输出内存管理单元（IOMMU / Arm SMMU）硬件拦截层*]))
  unit(draw, (7.48, 2.50), (9.52, 3.48), tiny[*设备上下文表*\ 按设备号索引\ 独立页表基址], bg: white, c: accent)
  unit(draw, (9.64, 2.50), (11.68, 3.48), tiny[*IOTLB 快表*\ 缓存热页映射\ 配合 PCIe ATS], bg: white, c: accent)
  unit(draw, (11.80, 2.50), (13.82, 3.48), tiny[*I/O 多级页表*\ 翻译 `IOVA->PA`\ 核验读写权限], bg: white, c: accent)

  line((8.83, 4.44), (8.83, 4.02), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.41, 4.44), (12.41, 4.02), stroke: 0.85pt + warn, mark: arrow(warn))

  // DRAM 物理内存分区
  unit(draw, (7.32, 1.00), (10.35, 1.82),
    tiny[*授权缓冲区物理页帧*\ `PA = 0x9180` 安全零拷贝], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (10.85, 1.00), (13.98, 1.82),
    tiny[*内核代码与密钥物理页*\ `PA = 0x0000` 严禁触碰], bg: warn.lighten(92%), c: warn)

  line((8.83, 2.34), (8.83, 1.84), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((12.41, 2.34), (12.41, 2.10), stroke: 0.9pt + warn)
  content((12.41, 1.98), anchor: "center", tiny(text(fill: warn)[*✕ 拦截报页故障*]))

  unit(draw, (7.32, 0.16), (13.98, 0.86),
    tiny[离散物理页拼成连续 IOVA 简化外设寻址\ 支撑用户态安全零拷贝并拦截越界 DMA 攻击],
    bg: white, c: ink)
})
