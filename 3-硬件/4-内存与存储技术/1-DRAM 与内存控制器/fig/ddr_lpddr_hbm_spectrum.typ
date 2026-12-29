// DDR5、LPDDR5X 与 HBM3 三维堆叠带宽能效谱系与多级控能状态机。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上部：三大代际标准架构谱系
  rect((0, 2.75), (17.6, 6.85), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.8, 6.42), anchor: "center", text(fill: accent, weight: "bold")[主流 DRAM 标准在容量、带宽与比特能耗上的取舍])

  unit(draw, (0.4, 3.15), (5.75, 5.92),
    small[通用模块 DDR5\ 双 32 位独立子通道\ BL16 突发传 64 B\ 1.1 V 加片上 ECC],
    bg: white, c: ink)

  unit(draw, (6.12, 3.15), (11.48, 5.92),
    small[移动标准 LPDDR5X\ 板载短走线低摆幅\ 随路时钟与深睡眠\ 64 位约 68.3 GB/s],
    bg: white, c: accent)

  unit(draw, (11.85, 3.15), (17.2, 5.92),
    small[三维堆叠 HBM3\ 硅穿孔叠 8–12 层\ 硅中介层 1024 位\ 单栈逾 819 GB/s],
    new: true, w: 0.9pt)

  // 下部：内存多级低功耗状态转换
  rect((0, 0.2), (17.6, 2.42), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((8.8, 2.04), anchor: "center", text(weight: "bold")[主存空闲期多级低功耗状态转换])

  unit(draw, (0.5, 0.48), (5.2, 1.65),
    small[活跃态 Active\ 零唤醒延迟],
    new: true)

  unit(draw, (6.3, 0.48), (11.3, 1.65),
    small[掉电态 Power-Down\ 关缓冲，纳秒唤醒],
    bg: white, c: accent)

  unit(draw, (12.4, 0.48), (17.1, 1.65),
    small[自刷新 Self-Refresh\ 关锁相环，片内保活],
    bg: okcol.lighten(91%), c: okcol)

  line((5.2, 1.06), (6.3, 1.06), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((11.3, 1.06), (12.4, 1.06), stroke: 0.85pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.65))
})
