// 3.5.1 设备控制器三类寄存器、PMIO 与 MMIO 编址空间及不可缓存强序访问约束图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左半栏：设备控制器结构与三类寄存器 (0 .. 6.85)
  rect((0, 0.10), (6.85, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.12), anchor: "center", [*设备控制器内部三类编程寄存器*])

  unit(draw, (0.24, 4.35), (2.06, 5.65),
    [*CPU 主机*\ #tiny[访存指令流\ 与中断接收]],
    bg: white, c: ink)

  // 总线箭头 (2.06 .. 3.05)
  line((2.06, 5.28), (3.05, 5.28), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.05, 5.00), (2.06, 5.00), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.05, 4.66), (2.06, 4.66), stroke: 0.85pt + warn, mark: arrow(warn))
  content((2.55, 5.50), anchor: "center", tiny(text(fill: accent)[读写事务]))
  content((2.55, 4.44), anchor: "center", tiny(text(fill: warn)[中断线]))

  // 设备控制器外框 (3.05 .. 6.62)
  rect((3.05, 1.72), (6.62, 5.75), radius: 0.10, fill: white, stroke: 0.85pt + accent)
  content((4.83, 5.48), anchor: "center", small(text(fill: accent)[*片上或板级设备控制器*]))

  unit(draw, (3.24, 4.25), (6.43, 5.18),
    [*控制寄存器 Control*\ #tiny[使能位、分频值、中断掩码]],
    new: true)
  unit(draw, (3.24, 3.10), (6.43, 4.03),
    [*状态寄存器 Status*\ #tiny[就绪位、忙标志、错误标志]],
    bg: warn.lighten(92%), c: warn)
  unit(draw, (3.24, 1.92), (6.43, 2.88),
    [*数据缓冲寄存器 Data*\ #tiny[收发窗口、读清写推副作用]],
    bg: okcol.lighten(90%), c: okcol)

  // 向下连接物理外设介质
  line((4.35, 1.72), (4.35, 1.28), stroke: 0.85pt + ink, mark: arrow(ink))
  line((5.30, 1.28), (5.30, 1.72), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (0.24, 0.28), (6.62, 1.26),
    [*物理外设与九个数量级速率跨度*\ #tiny[键盘百字节每秒 -> 串口万字节每秒 -> 高速闪存吉字节每秒]],
    bg: white, c: ink)

  // 右半栏：PMIO vs MMIO 与不可缓存强序内存属性 (7.12 .. 14.20)
  rect((7.12, 0.10), (W, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.66, 6.12), anchor: "center", [*两类设备编址范式与设备内存访问铁律*])

  // PMIO 框 (宽 3.12, 高 1.56)
  unit(draw, (7.35, 4.18), (10.52, 5.75),
    [*独立端口编址 PMIO*\ #tiny[专属 `64 KiB` 端口空间\ 专用 `IN` 与 `OUT` 指令\ 常见于传统 x86 外设]],
    bg: white, c: ink)

  // MMIO 框 (宽 3.18, 高 1.56)
  unit(draw, (10.78, 4.18), (13.98, 5.75),
    [*内存映射编址 MMIO*\ #tiny[共享统一物理地址空间\ 复用常规 `LW`/`SW` 指令\ RISC-V 与 ARM 采用]],
    new: true)

  // MMIO 三重防护层 (宽 6.63, 高 1.04)
  unit(draw, (7.35, 2.92), (13.98, 3.96),
    [*页表与物理内存属性（Uncacheable / Device）*\ #tiny[绕过各级 SRAM 高速缓存，禁止预取、写合并与硬件乱序]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.35, 1.60), (13.98, 2.68),
    [*编译器语义约束（C 语言 `volatile` 限定符）*\ #tiny[每次读写均有硬件副作用，禁止寄存器暂存与死代码消除]],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (7.35, 0.28), (13.98, 1.36),
    [*处理器顺序保证（`fence iorw, iorw` 内存栅栏）*\ #tiny[强制前序数据或配置落定后，才向控制寄存器拍发启动令]],
    bg: okcol.lighten(90%), c: okcol)
})
