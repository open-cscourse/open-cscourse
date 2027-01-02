// 跨抽象层次的模拟与建模保真度-速度权衡谱系
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  // 坐标轴
  line((2.1, 1.3), (16.8, 1.3), stroke: 0.9pt + ink, mark: arrow(ink))
  line((2.1, 1.3), (2.1, 7.45), stroke: 0.9pt + ink, mark: arrow(ink))

  content((9.5, 0.55), anchor: "center", small[微结构时序与物理硬件保真度])
  content((1.05, 4.5), anchor: "center", small[模拟吞吐\ 指令/秒])

  // 纵轴对数刻度与辅助虚线
  for (y, lbl) in ((2.1, [$10^4$]), (3.15, [$10^5$]), (4.2, [$10^6$]), (5.25, [$10^7$]), (6.3, [$10^8$]), (7.05, [$10^9$])) {
    line((1.98, y), (2.1, y), stroke: 0.75pt + slate)
    line((2.1, y), (16.5, y), stroke: (paint: border, thickness: 0.5pt, dash: "dotted"))
    content((1.55, y), anchor: "east", tiny(text(fill: slate, lbl)))
  }

  // 1. 解析模型与功能模拟
  boxnode(draw, (2.4, 5.95), (6.5, 7.25),
    small(text(fill: blue)[解析模型 / 功能模拟\ Roofline, QEMU ($10^8$–$10^9$)\ 无微结构流水线时序]),
    bg: blue_bg, c: blue)

  // 2. 踪迹驱动模拟
  boxnode(draw, (5.2, 4.05), (9.5, 5.35),
    small(text(fill: accent)[指令踪迹驱动模拟\ Ramulator ($10^6$–$10^7$)\ 缺误推测与锁争用反馈]),
    bg: white, c: accent)

  // 3. 周期级执行驱动模拟
  boxnode(draw, (7.6, 1.65), (12.1, 3.0),
    small(text(fill: orange)[周期级执行驱动模拟\ gem5 O3 ($10^4$–$3 times 10^5$)\ 精确时序但慢四五个量级]),
    bg: orange_bg, c: orange)

  // 4. SimPoint 相位采样跃升
  boxnode(draw, (10.8, 4.55), (15.5, 5.9),
    small(text(fill: green)[SimPoint BBV 相位采样\ 仅模拟代表片段 ($125 times$ 加速)\ 误差 $< 1\%$，兼顾速度精度]),
    bg: green_bg, c: green)

  line((10.5, 3.0), (12.3, 4.55), stroke: 1.1pt + green, mark: arrow(green))
  content((12.45, 3.65), anchor: "west", tiny(text(fill: green)[聚类加权提速]))

  // 5. FPGA 原型与 RTL 物理综合
  boxnode(draw, (12.8, 1.65), (17.1, 3.15),
    small(text(fill: redc)[FPGA 原型 / RTL 综合\ $50$–$200$ MHz 硬件速\ 核定面积主频与热功耗]),
    bg: red_bg, c: redc)

  line((6.5, 6.2), (7.1, 5.35), stroke: (paint: slate, thickness: 0.7pt, dash: "dashed"))
  line((7.8, 4.05), (8.9, 3.0), stroke: (paint: slate, thickness: 0.7pt, dash: "dashed"))
  line((12.1, 2.35), (12.8, 2.35), stroke: 0.85pt + redc, mark: arrow(redc))
})
