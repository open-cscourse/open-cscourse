// 处理器软硬件协同差分测试（DiffTest）锁步架构状态比对图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  rect((0, 0.15), (W, 5.95), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((W / 2, 5.60), anchor: "center", [*处理器软硬件协同验证（Cosimulation & DiffTest）提交级锁步比对架构*])

  // 左侧：受约束随机指令流生成器
  unit(draw, (0.24, 1.35), (3.04, 4.75),
    tiny[*受约束随机指令生成*\ \ 高概率构造相邻指令\ 目的与源寄存器重叠\ （触发写后读冒险）\ \ 交织除零、访存越界\ 与特权陷入指令序列],
    bg: white, c: ink, w: 0.82pt)

  // 中上：黄金 ISA 参考模型
  unit(draw, (3.88, 3.46), (10.02, 5.06),
    tiny[*黄金指令集参考模拟器（Golden ISA Model，如 Spike）*\ 按架构手册逐条串行解释，无流水线冒险与缓存干扰\ 每执行完一条指令即输出标准架构状态快照],
    bg: okcol.lighten(92%), c: okcol, w: 0.85pt)

  // 中下：待测流水线硬件设计 DUT
  rect((3.88, 1.00), (10.02, 3.04), radius: 0.10, stroke: 0.85pt + accent, fill: accent.lighten(93%))
  content((6.95, 2.74), anchor: "center", tiny(text(fill: accent)[*待测处理器微结构设计（Pipeline RTL DUT）*]))

  let stages = ([`IF` 取指], [`ID` 译码], [`EX` 执行], [`MEM` 访存], [`WB` 提交])
  for i in range(5) {
    let sx = 4.08 + i * 1.17
    unit(draw, (sx, 1.68), (sx + 1.05, 2.44), tiny[#stages.at(i)], bg: white, c: accent, w: 0.75pt)
    if i < 4 {
      line((sx + 1.06, 2.06), (sx + 1.16, 2.06), stroke: 0.7pt + accent)
    }
  }
  content((6.95, 1.31), anchor: "center", tiny[含多级旁路转发（Forwarding）、停顿与精确异常冲刷])

  // 右侧：提交级锁步状态比对器
  unit(draw, (10.68, 1.00), (13.96, 5.06),
    tiny[*提交级锁步比对器*\ *（Commit Checker）*\ \ 每退休一条指令即时核对\ 1. 程序计数器 `PC`\ 2. 目的通用寄存器写回值\ 3. 控制状态寄存器 `CSR`\ 4. 内存写地址与写数据\ \ *失配即刻冻结第一现场*],
    bg: warn.lighten(92%), c: warn, w: 0.88pt)

  // 连线
  line((3.07, 3.88), (3.85, 4.24), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((3.07, 2.38), (3.85, 2.02), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.46, 3.14), anchor: "center", tiny[同源\ 指令])

  line((10.05, 4.24), (10.65, 3.75), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((10.05, 2.02), (10.65, 2.48), stroke: 0.85pt + accent, mark: arrow(accent))

  content((W / 2, 0.48), anchor: "center",
    small[把“数万周期后程序崩溃”转化为“偏离架构规约的第一条退休指令当拍报警”，大幅压缩硬件排障半径])
})
