// 3.5.1 轮询中断开销反转规律与 RISC-V PLIC 平台级中断控制器架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏：轮询 vs 中断的 CPU 开销与反转边界 (0 .. 4.65)
  rect((0, 0.10), (4.65, 6.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((2.32, 6.28), anchor: "center", [*轮询与中断开销反转*])

  // 迷你坐标图 (x: 0.28..4.38, y: 3.22..5.88)
  rect((0.28, 3.22), (4.38, 5.88), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(40%))
  line((0.68, 3.60), (4.15, 3.60), stroke: 0.75pt + ink, mark: arrow(ink))
  line((0.68, 3.60), (0.68, 5.70), stroke: 0.75pt + ink, mark: arrow(ink))
  content((2.45, 3.38), anchor: "center", tiny[外设事件速率（对数尺度）])
  content((1.78, 5.60), anchor: "center", tiny[CPU 占用 `100%`])
  line((0.68, 5.36), (4.05, 5.36), stroke: (paint: ink.lighten(45%), thickness: 0.6pt, dash: "dashed"))

  line((0.72, 4.94), (4.02, 4.94), stroke: 1.05pt + accent)
  content((1.65, 5.12), anchor: "center", tiny(text(fill: accent)[混合轮询上限]))

  line((0.72, 3.68), (2.30, 4.12), (3.32, 5.36), (3.70, 5.67), stroke: 1.05pt + warn)
  content((2.58, 4.57), anchor: "center", tiny(text(fill: warn)[逐事件中断]))

  line((0.72, 3.64), (3.08, 3.90), (4.02, 4.54), stroke: 1.05pt + okcol)
  content((3.12, 3.76), anchor: "center", tiny(text(fill: okcol)[FIFO 水位中断]))

  unit(draw, (0.24, 1.78), (4.41, 2.98),
    [*低频交互外设（百赫兹）*\ #tiny[中断仅耗十万分之几算力\ 忙等轮询空转烧毁整核周期]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.24, 0.30), (4.41, 1.54),
    [*百万事件每秒高速设备*\ #tiny[中断保存现场引发活锁过载\ 主动轮询消除上下文切换]],
    bg: warn.lighten(92%), c: warn)

  // 右栏：RISC-V PLIC 平台级中断控制器流水线与 MSI 演进 (4.90 .. 14.20)
  rect((4.90, 0.10), (W, 6.60), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((9.55, 6.28), anchor: "center", [*RISC-V PLIC 平台级中断控制器仲裁与认领闭环*])

  let srcs = (
    (5.36, [源 `1` 定时器], [网关 | 优先级 `2`]),
    (4.18, [源 `2` 串口], [网关 | 优先级 `5`]),
    (3.00, [源 `3` 键盘], [网关 | 优先级 `5`]),
  )
  for (yc, sname, sprio) in srcs {
    unit(draw, (5.12, yc - 0.45), (7.28, yc + 0.45),
      [*#sname*\ #tiny[#sprio]],
      bg: white, c: ink)
    line((7.28, yc), (7.68, yc), stroke: 0.8pt + accent, mark: arrow(accent))
  }

  // 待决位图 IP 与使能矩阵 IE (宽 2.30, 高 3.38)
  unit(draw, (7.68, 2.52), (9.98, 5.88),
    [*待决位图 `IP`*\ #tiny[锁存未认领请求]\ #v(3pt) *使能矩阵 `IE`*\ #tiny[按上下文独立\ 屏蔽各中断源]\ #v(3pt) *同级决胜规则*\ #tiny[源号小者优先]],
    new: true)

  line((9.98, 4.50), (10.38, 4.50), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (10.38, 3.38), (12.40, 5.82),
    [*阈值过滤*\ #tiny[仅放行优先级\ 严格大于\ `Threshold`\ 的最高请求]],
    bg: warn.lighten(92%), c: warn)

  line((12.40, 4.70), (12.74, 4.70), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (12.74, 3.78), (13.98, 5.82),
    [*Hart `0`*\ #tiny[`MEIP`\ 置位\ 陷入处理]],
    bg: white, c: ink)

  // Claim / Complete 闭环框 (宽 6.30, 高 1.04)
  unit(draw, (7.68, 1.36), (13.98, 2.38),
    [*原子认领 `Claim` 与完成通知 `Complete`*\ #tiny[读 `Claim` 取源号并关网关，写 `Complete` 重开网关]],
    bg: okcol.lighten(90%), c: okcol)
  line((13.36, 3.78), (13.36, 2.38), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((7.68, 1.87), (6.20, 1.87), (6.20, 2.55), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 底部 MSI 演进说明条 (宽 8.86, 高 0.94)
  unit(draw, (5.12, 0.26), (13.98, 1.20),
    [*消息信号中断（MSI / MSI-X）消解物理引脚瓶颈*\ #tiny[高速外设向中断控制器门铃地址发内存写事务，支持数千独立向量直投多核]],
    bg: white, c: accent)
})
