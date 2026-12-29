// 处理器软硬件协同验证与提交级差分测试锁步比对架构图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.2), (17.3, 6.6), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(58%))
  content((8.65, 6.14), anchor: "center", [处理器提交级差分测试 (DiffTest) 锁步架构])

  // 左：受约束随机指令流
  unit(draw, (0.4, 1.40), (4.05, 5.40),
    tiny[受约束随机指令流\ \ 聚焦热点寄存器\ `x1, x2, x3`\ 激发旁路冒险\ 与除零边界],
    bg: white, c: ink)

  // 中上：黄金参考模拟器
  unit(draw, (4.85, 3.80), (12.45, 5.48),
    tiny[黄金参考模拟器 (Golden ISA)\ 按手册串行解释，无流水线冒险],
    bg: okcol.lighten(92%), c: okcol)

  // 中下：五级流水线待测设计
  rect((4.85, 1.25), (12.45, 3.40), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(93%))
  content((8.65, 3.06), anchor: "center", tiny(text(fill: accent)[五级流水线待测设计 (RTL DUT)]))

  let stages = ([`IF`], [`ID`], [`EX`], [`MEM`], [`WB`])
  for i in range(5) {
    let sx = 5.15 + i * 1.46
    unit(draw, (sx, 1.85), (sx + 1.16, 2.70), tiny[#stages.at(i)], bg: white, c: accent, w: 0.75pt)
    if i < 4 {
      line((sx + 1.18, 2.28), (sx + 1.44, 2.28), stroke: 0.75pt + accent)
    }
  }
  content((8.65, 1.52), anchor: "center", tiny[含旁路转发与精确异常冲刷])

  // 右：提交级锁步比对器
  unit(draw, (13.25, 1.25), (16.9, 5.48),
    tiny[提交级锁步比对器\ \ 每退休一条指令\ 当拍核对：\ `PC` 与寄存器值\ `mepc / mcause`\ 内存写轨迹\ \ 失配即刻冻结],
    bg: bad.lighten(92%), c: bad)

  line((4.08, 4.25), (4.82, 4.65), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((4.08, 2.55), (4.82, 2.32), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.48, 4.65), (13.22, 4.05), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.48, 2.32), (13.22, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))

  content((8.65, 0.65), anchor: "center", tiny[首条违例退休指令当拍报警，排障收敛至单拍])
})
