// 3.6.3 UVM 分层验证平台架构与代码/功能交叉覆盖率双收敛闭环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 7.60] 分层自动化验证平台闭环
  rect((0, 0), (7.60, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.80, 6.16), anchor: "center", [*分层自动化测试平台闭环（UVM 思想）*])

  // 事务层框
  rect((0.22, 3.25), (7.38, 5.82), radius: 0.10, fill: accent.lighten(94%), stroke: 0.70pt + accent)
  content((1.15, 5.58), anchor: "center", tiny(text(fill: accent)[*事务验证层*]))

  unit(draw, (0.40, 4.30), (2.52, 5.34),
    tiny[*受约束随机激励*\ Sequencer \ 按协议权重生成], bg: white, c: accent)

  unit(draw, (2.82, 4.30), (5.00, 5.34),
    tiny[*事务级计分板*\ Scoreboard \ 比对实测与预期], bg: white, c: okcol)

  unit(draw, (5.28, 4.30), (7.22, 5.34),
    tiny[*覆盖率收集器*\ Functional Cov \ 追踪交叉状态仓], bg: white, c: warm)

  unit(draw, (2.82, 3.40), (5.00, 4.02),
    tiny[*参考预测黄金队列*], bg: okcol.lighten(92%), c: okcol)
  line((3.91, 4.02), (3.91, 4.30), stroke: 0.75pt + okcol, mark: arrow(okcol))

  // 覆盖率反馈箭头（从收集器顶部绕回激励器顶部）
  line((6.25, 5.34), (6.25, 5.66), (1.95, 5.66), (1.95, 5.34),
    stroke: (paint: warm, thickness: 0.8pt, dash: "dashed"), mark: arrow(warm))
  content((4.10, 5.54), anchor: "center", tiny(text(fill: warm)[调整约束权重与补充定向种子]))

  // 信号驱动与采样层 + DUT
  unit(draw, (0.40, 1.88), (2.52, 2.86),
    tiny[*驱动器 (Driver)*\ 事务降维转引脚拍], bg: white, c: accent)
  line((1.46, 4.30), (1.46, 2.86), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (2.82, 0.30), (5.00, 1.44),
    tiny[*待测 RTL 设计*\ *(DUT)*\ 逐拍时钟驱动执行], bg: warn.lighten(92%), c: warn, w: 0.9pt)
  line((1.46, 1.88), (1.46, 0.87), (2.82, 0.87), stroke: 0.8pt + ink, mark: arrow(ink))
  content((2.10, 1.10), anchor: "center", tiny[输入引脚])

  unit(draw, (5.20, 1.88), (7.26, 2.86),
    tiny[*监视器 (Monitor)*\ 引脚升维至事务], bg: white, c: accent)
  line((5.00, 0.87), (6.25, 0.87), (6.25, 1.88), stroke: 0.8pt + ink, mark: arrow(ink))
  content((5.62, 1.10), anchor: "center", tiny[输出引脚])

  // 输入旁路监听
  line((2.15, 0.87), (2.15, 1.62), (5.75, 1.62), (5.75, 1.88),
    stroke: (paint: ink.lighten(25%), thickness: 0.65pt, dash: "dashed"), mark: arrow(ink))

  // Monitor 上传至 Scoreboard 与 Coverage Collector
  line((5.85, 2.86), (4.55, 4.30), stroke: 0.75pt + okcol, mark: arrow(okcol))
  line((6.25, 2.86), (6.25, 4.30), stroke: 0.75pt + warm, mark: arrow(warm))

  // 右栏 [7.90, 14.18] 代码覆盖率与 3x4 功能交叉覆盖率矩阵
  rect((7.90, 0), (14.18, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((11.04, 6.16), anchor: "center", [*双维覆盖率闭环与交叉状态矩阵*])

  // 3x4 交叉覆盖矩阵可视化
  rect((8.12, 2.52), (13.96, 5.82), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((11.04, 5.54), anchor: "center", tiny(text(fill: accent)[*FIFO 状态 $times$ 读写请求交叉覆盖仓（`12` 仓）*]))

  let ops = ([空闲], [仅写], [仅读], [同拍读写])
  for c in range(4) {
    content((9.72 + c * 1.15, 5.14), anchor: "center", tiny[*#ops.at(c)*])
  }
  let states = ([空态], [半满], [满态])
  for r in range(3) {
    let y0 = 4.44 - r * 0.62
    content((8.64, y0 + 0.23), anchor: "center", tiny[*#states.at(r)*])
    for c in range(4) {
      let x0 = 9.18 + c * 1.15
      let hit_naive = r < 2
      rect((x0, y0), (x0 + 1.08, y0 + 0.46), radius: 0.05,
        fill: if hit_naive { okcol.lighten(80%) } else { warm.lighten(80%) },
        stroke: 0.65pt + (if hit_naive { okcol } else { warm }))
      content((x0 + 0.54, y0 + 0.23), anchor: "center",
        tiny[#if hit_naive [常规命中] else [反馈补中]])
    }
  }
  content((11.04, 2.78), anchor: "center",
    tiny[轻载随机仅中 `8/12` 仓，加权反馈达 `12/12` 满覆盖])

  // 双收敛判据框
  unit(draw, (8.12, 1.30), (10.92, 2.32),
    tiny[*代码覆盖率*\ 行/分支/翻转/状态机\ 核验已写代码均执行], bg: white, c: accent)
  unit(draw, (11.16, 1.30), (13.96, 2.32),
    tiny[*功能交叉覆盖率*\ 规约状态点笛卡尔积\ 核验漏写功能与并发角], bg: white, c: warm)

  line((9.52, 1.30), (10.50, 0.96), stroke: 0.75pt + ink, mark: arrow(ink))
  line((12.56, 1.30), (11.58, 0.96), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (8.12, 0.24), (13.96, 0.96),
    tiny[*双覆盖达标且计分板零偏差 $->$ 签署功能冻结*],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)
})
