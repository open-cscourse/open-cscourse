// 图 1：五级流水线 RISC-V 数据通路与四组级间寄存器。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let stages = (
    (0.0, "IF 取指", "PC + 指令存储\n分支目标预测"),
    (3.1, "ID 译码", "寄存器堆读出\n冒险检测单元"),
    (6.2, "EX 执行", "ALU 与旁路选择\n分支条件判决"),
    (9.3, "MEM 访存", "数据存储读写\nLW / SW 访存"),
    (12.4, "WB 写回", "结果写回 rd\n前半周期生效"),
  )

  for (x, title, desc) in stages {
    unit(draw, (x, 2.05), (x + 2.20, 4.15),
      [*#title*\ #v(2pt) #tiny[#desc]],
      bg: white, c: ink, w: 0.85pt)
  }

  // 四组级间流水寄存器
  let regs = (
    (2.38, "IF/ID"),
    (5.48, "ID/EX"),
    (8.58, "EX/MEM"),
    (11.68, "MEM/WB"),
  )
  for (rx, label) in regs {
    rect((rx, 1.80), (rx + 0.54, 4.40), radius: 0.08, fill: accent.lighten(86%), stroke: 0.9pt + accent)
    content((rx + 0.27, 4.66), anchor: "center", tiny(text(fill: accent)[*#label*]))
    // 左右主数据通路箭头
    line((rx - 0.18, 3.10), (rx, 3.10), stroke: 0.85pt + ink, mark: arrow(ink))
    line((rx + 0.54, 3.10), (rx + 0.72, 3.10), stroke: 0.85pt + ink, mark: arrow(ink))
  }

  // WB 写回寄存器堆的回传总线
  line((13.50, 2.05), (13.50, 1.10), (4.20, 1.10), (4.20, 2.05),
    stroke: 0.85pt + ok, mark: arrow(ok))
  content((8.85, 0.82), anchor: "center", tiny(text(fill: ok)[写回数据总线（WB 前半周期写入，ID 后半周期读出）]))

  // EX 分支纠偏重定向回 PC
  line((7.30, 4.15), (7.30, 5.10), (1.10, 5.10), (1.10, 4.15),
    stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((4.20, 5.34), anchor: "center", tiny(text(fill: warn)[分支误预测：冲刷 IF/ID 与 ID/EX，并重定向 PC]))

  // 底部说明
  content((7.30, 0.22), anchor: "center",
    small[每个时钟上升沿同步锁存四组级间寄存器，使五条指令在硬件中重叠推进])
})
