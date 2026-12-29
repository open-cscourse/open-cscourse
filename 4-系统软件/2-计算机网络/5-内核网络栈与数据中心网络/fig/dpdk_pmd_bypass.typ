#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  node(draw, (0.0, 3.85), (5.5, 6.80),
    [常驻大页内存池\ 2 MiB / 1 GiB 大页\ 定长池 `rte_mempool`\ 免 TLB 缺失与分配],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((5.58, 5.32), (6.22, 5.32), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (6.3, 3.85), (11.9, 6.80),
    [独占绑核轮询驱动 PMD\ 隔离核死循环取批\ 零中断与零特权切换\ 150 周期（20 Mpps）],
    fill-c: accent.lighten(90%), stroke-c: accent)

  line((11.98, 5.32), (12.62, 5.32), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (12.7, 3.85), (17.8, 6.80),
    [无锁环形队列 `rte_ring`\ 缓存行对齐防伪共享\ 仅传 8 B 缓冲指针\ 直连用户态业务],
    fill-c: white, stroke-c: accent)

  line((0.0, 3.15), (17.8, 3.15), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))
  content((9.1, 3.40), anchor: "center", small(text(fill: muted)[用户态 / 内核态边界]))

  node(draw, (0.0, 0.0), (11.9, 2.10),
    [多队列高速网卡（寄存器直映用户态）\ 关硬中断，经 IOMMU 隔离直写大页池],
    fill-c: soft, stroke-c: ink)

  line((2.75, 2.15), (2.75, 3.80), stroke: 1.0pt + accent, mark: arrow(accent))
  content((2.95, 2.65), anchor: "west", small(text(fill: accent)[零拷贝 DMA]))

  node(draw, (12.7, 0.0), (17.8, 2.70),
    [Linux 内核控制面\ 启动期 VFIO 配置\ IOMMU 页表映射\ 数据面零参与],
    fill-c: white, stroke-c: muted)
})
