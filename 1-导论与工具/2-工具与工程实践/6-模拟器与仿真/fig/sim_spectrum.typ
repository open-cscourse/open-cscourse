// 1.2.6 模拟与仿真的速度精度权衡谱系与研发左移价值图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.16

  // 左侧标题
  content((4.40, 5.65), anchor: "center", small(text(fill: ink)[*模拟与仿真层级的速度与时序精度谱系*]))

  // 左侧纵向双箭头坐标轴（x = 0.35）
  line((0.35, 0.45), (0.35, 5.25), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.72))
  content((0.05, 5.38), anchor: "west", tiny(text(fill: accent)[*高速抽象*]))
  content((0.05, 0.22), anchor: "west", tiny(text(fill: warn)[*高精硬件*]))

  let tiers = (
    (4.32, accent.lighten(88%), accent, [*动态二进制翻译模拟器（如 QEMU）*],
      [约 `100` 至 `1000 MIPS` 吞吐，仅维护指令架构状态，无微结构周期耗时]),
    (3.32, accent.lighten(93%), accent, [*解释型参考模型与事件仿真（Spike / GVSoC）*],
      [约 `1` 至 `50 MIPS` 吞吐，提供黄金指令语义或片上系统周期近似时序]),
    (2.32, white, ink, [*周期级详细微结构仿真器（如 gem5 O3）*],
      [约 `0.05` 至 `0.5 MIPS` 吞吐，逐拍建模乱序发射队列、分支预测与缓存]),
    (1.32, warn.lighten(94%), warn, [*寄存器传输级软件仿真器（如 Verilator）*],
      [约 `0.1` 至 `10 kHz` 等效时钟，精确翻转每一级触发器、多路器与总线信号]),
    (0.32, ok_c.lighten(92%), ok_c, [*现场可编程门阵列硬件原型（FPGA 验证板）*],
      [约 `5` 至 `100 MHz` 硬件运行，真实电路综合网表，重编译耗时且探针受限]),
  )

  for (y, bg_c, st_c, title, desc) in tiers {
    unit(draw, (0.75, y), (8.75, y + 0.86),
      align(center)[#small(title) \ #v(1.5pt) #tiny(desc)],
      bg: bg_c, c: st_c, w: 0.8pt)
  }

  // 右侧软件仿真三大工程价值（x: 9.15 .. 14.16，宽 5.01 cm）
  content((11.65, 5.65), anchor: "center", small(text(fill: accent)[*软件模拟与仿真的三大核心价值*]))

  unit(draw, (9.15, 3.82), (W, 5.18),
    align(center)[#text(fill: accent)[*一、研发周期左移并行*] \ #v(2pt)
      #tiny[在晶圆流片与回片前数月先行 \ 启动编译器、操作系统内核与 \ 智能计算算子库的全栈移植]],
    new: true, w: 0.85pt)

  unit(draw, (9.15, 2.07), (W, 3.43),
    align(center)[#text(fill: accent)[*二、零侵入全状态可观测*] \ #v(2pt)
      #tiny[随时检视流水线队列、页表项 \ 与片上总线事务，彻底消除裸 \ 机物理探针引入的时序扰动]],
    new: true, w: 0.85pt)

  unit(draw, (9.15, 0.32), (W, 1.68),
    align(center)[#text(fill: warn)[*三、确定性重放与黄金预言*] \ #v(2pt)
      #tiny[固定事件顺序单步复现偶发多 \ 核竞态异常，并为硬件差分验 \ 证提供逐指令标准答案参照]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  line((8.75, 4.75), (9.15, 4.50), stroke: 0.75pt + accent, mark: arrow(accent))
  line((8.75, 2.75), (9.15, 2.75), stroke: 0.75pt + accent, mark: arrow(accent))
  line((8.75, 3.75), (9.15, 1.00), stroke: 0.75pt + warn, mark: arrow(warn))
})
