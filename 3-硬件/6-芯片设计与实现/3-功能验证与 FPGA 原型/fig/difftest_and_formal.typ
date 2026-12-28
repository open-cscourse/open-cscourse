// 3.6.3 处理器提交级协同差分测试（DiffTest）与形式化验证（BMC / LEC）原理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.92] 提交级协同差分测试 DiffTest
  rect((0, 0), (6.92, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.46, 6.16), anchor: "center", [*协同差分测试（Commit-Level DiffTest）*])

  unit(draw, (0.30, 5.10), (6.62, 5.76),
    tiny[*共享测试指令流（操作码随机程序 / 操作系统内核映像）*],
    bg: accent.lighten(92%), c: accent)

  line((1.80, 5.10), (1.80, 4.62), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.12, 5.10), (5.12, 4.62), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (0.30, 2.96), (3.32, 4.62),
    tiny[*待测流水线 RTL*\ *(DUT)*\ 多级乱序与缓存停顿\ 分支预测冲刷气泡\ 逐时钟拍推进],
    bg: white, c: accent, w: 0.85pt)

  unit(draw, (3.64, 2.96), (6.62, 4.62),
    tiny[*黄金参考模型*\ *(C++ ISS)*\ 无微结构停顿细节\ 仅维护架构可见态\ 按退休事件单步执行],
    bg: white, c: okcol, w: 0.85pt)

  // 异步中断与外设 MMIO 注入通道
  unit(draw, (0.30, 1.80), (6.62, 2.58),
    tiny[*DPI-C 异步事件同步注入层*\ 实时向 ISS 注入外部中断号与外设 MMIO 读值],
    bg: warm.lighten(91%), c: warm)
  line((1.80, 2.96), (1.80, 2.58), stroke: 0.75pt + warm, mark: arrow(warm))
  line((5.12, 2.58), (5.12, 2.96), stroke: 0.75pt + warm, mark: arrow(warm))

  // 提交级锁步比对器
  unit(draw, (0.30, 0.26), (6.62, 1.42),
    tiny[*提交级锁步裁决器（仅在 `valid_commit` 触发）*\ 比对退休 `PC`、寄存器写回与 `CSR`，失配即停机],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)
  line((1.10, 2.96), (1.10, 1.42), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.85, 2.96), (5.85, 1.42), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 右栏 [7.22, 14.18] 形式化验证 BMC 与 LEC
  rect((7.22, 0), (14.18, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.70, 6.16), anchor: "center", [*形式化数学证明（有界模型检验与等价检查）*])

  // 上半：有界模型检验 BMC
  rect((7.44, 2.74), (13.96, 5.80), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((10.70, 5.52), anchor: "center",
    tiny(text(fill: accent)[*有界模型检验（BMC）穷尽深层角落反例*]))

  unit(draw, (7.64, 4.18), (10.58, 5.20),
    tiny[*RTL 状态转移展开 $B$ 拍*\ $s_0 -> s_1 -> dots -> s_B$\ 免人工编写激励向量], bg: accent.lighten(93%), c: accent)

  unit(draw, (10.84, 4.18), (13.76, 5.20),
    tiny[*SVA 时序断言求反*\ 如违背队列计数不变量\ 或应答超时 $not P(s_t)$], bg: warm.lighten(92%), c: warm)

  line((9.11, 4.18), (10.15, 3.84), stroke: 0.75pt + ink, mark: arrow(ink))
  line((12.30, 4.18), (11.25, 3.84), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (7.64, 2.88), (13.76, 3.86),
    tiny[*SAT / SMT 求解器*\ 可满足则输出*最短反例波形*（`8` 拍破回绕漏洞）\ 不可满足则证明 $B$ 拍内*零违例*],
    bg: grey.lighten(40%), c: ink)

  // 下半：逻辑等价性检查 LEC
  rect((7.44, 0.24), (13.96, 2.50), radius: 0.10, fill: white, stroke: 0.8pt + okcol)
  content((10.70, 2.22), anchor: "center",
    tiny(text(fill: okcol)[*逻辑等价性检查（LEC）守卫综合与 ECO 网表*]))

  unit(draw, (7.64, 0.96), (9.68, 1.92),
    tiny[*黄金 RTL 逻辑锥*\ 寄存器间布尔函数], bg: accent.lighten(93%), c: accent)
  unit(draw, (9.88, 0.96), (11.82, 1.92),
    tiny[*门级网表逻辑锥*\ 综合后标准单元], bg: okcol.lighten(92%), c: okcol)
  unit(draw, (12.00, 0.96), (13.80, 1.92),
    tiny[*异或判零求解*\ $F_"RTL" xor F_"Net" equiv 0$], bg: warn.lighten(92%), c: warn)

  line((9.68, 1.44), (9.88, 1.44), stroke: 0.7pt + ink)
  line((11.82, 1.44), (12.00, 1.44), stroke: 0.75pt + ink, mark: arrow(ink))

  content((10.70, 0.54), anchor: "center",
    tiny[免除门级慢速向量回归，数学核验综合前后布尔恒等])
})
