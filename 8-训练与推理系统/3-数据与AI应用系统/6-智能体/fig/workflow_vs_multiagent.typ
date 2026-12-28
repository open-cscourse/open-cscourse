// 8.3.6 确定性编排工作流、自主动态智能体与子智能体上下文隔离架构对比图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 确定性编排工作流 (x 0.0 .. 4.45, y 0.0 .. 7.40)
  rect((0.0, 0.0), (4.45, 7.40), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.22, 7.05), anchor: "center", text(weight: "bold", fill: accent, [1. 确定性编排工作流]))
  content((2.22, 6.62), anchor: "center", tiny[宿主代码驱动有向无环图（控制流固定）])

  unit(draw, (0.95, 5.55), (3.50, 6.32), bg: white, c: accent, [
    #tiny[*步骤 A 意图分类路由*]
  ])
  line((1.75, 5.55), (1.15, 4.98), stroke: 0.75pt + accent, mark: arrow(accent))
  line((2.70, 5.55), (3.30, 4.98), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.22, 4.10), (2.10, 4.98), bg: white, c: accent, [
    #tiny[*并行分支 1*\ 结构提取]
  ])
  unit(draw, (2.35, 4.10), (4.23, 4.98), bg: white, c: accent, [
    #tiny[*并行分支 2*\ 规则核对]
  ])
  line((1.15, 4.10), (1.85, 3.52), stroke: 0.75pt + accent, mark: arrow(accent))
  line((3.30, 4.10), (2.60, 3.52), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.75, 2.65), (3.70, 3.52), bg: accent.lighten(90%), c: accent, [
    #tiny[*步骤 C 扇入聚合与格式化*]
  ])

  unit(draw, (0.22, 0.22), (4.23, 2.35), bg: white, c: accent, [
    #small[*工程选型准则*]\
    #tiny[涵盖提示链、路由、扇出扇入\ 路径预先穷举，单测边界清晰\ 延迟与词元成本高度可预测\ *凡流程固定任务均应优先采用*]
  ])

  // 中栏 自主动态智能体 (x 4.80 .. 9.25, y 0.0 .. 7.40)
  rect((4.80, 0.0), (9.25, 7.40), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.02, 7.05), anchor: "center", text(weight: "bold", fill: amb, [2. 自主动态循环智能体]))
  content((7.02, 6.62), anchor: "center", tiny[模型自主决定下一步动作与终止时机])

  unit(draw, (5.25, 5.20), (8.80, 6.28), bg: amb.lighten(90%), c: amb, [
    #small[*策略大模型控制器*]\
    #tiny[根据实时报错与搜索发现动态改计划]
  ])
  line((6.20, 5.20), (6.20, 4.18), stroke: 0.85pt + amb, mark: arrow(amb))
  line((7.85, 4.18), (7.85, 5.20), stroke: 0.85pt + okc, mark: arrow(okc))
  content((5.58, 4.70), anchor: "center", tiny[`Action`])
  content((8.52, 4.70), anchor: "center", tiny[`Obs`])

  unit(draw, (5.25, 3.00), (8.80, 4.18), bg: white, c: okc, [
    #small[*开放动态外部环境*]\
    #tiny[未知代码库、动态网页与命令行\ 步数 T 随反馈演进，运行前未知]
  ])

  unit(draw, (5.02, 0.22), (9.03, 2.35), bg: white, c: amb, [
    #small[*工程选型准则*]\
    #tiny[仅当分支与步数取决于环境反馈\ 无法预先硬编码时才启用自主权\ 伴随单窗口上下文只进不出膨胀\ 与长链误差级联两大系统挑战]
  ])

  // 右栏 子智能体独立上下文隔离 (x 9.60 .. 14.20, y 0.0 .. 7.40)
  rect((9.60, 0.0), (14.20, 7.40), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.90, 7.05), anchor: "center", text(weight: "bold", fill: okc, [3. 子智能体上下文隔离]))
  content((11.90, 6.62), anchor: "center", tiny[独立窗口消化中间噪声（上下文垃圾回收）])

  unit(draw, (10.10, 5.38), (13.70, 6.32), bg: okc.lighten(88%), c: okc, [
    #small[*主控父智能体（4K 洁净窗口）*]\
    #tiny[只保留全局拆解状态与精炼结论]
  ])

  line((11.10, 5.38), (10.70, 4.65), stroke: 0.75pt + okc, mark: arrow(okc))
  line((12.70, 5.38), (13.10, 4.65), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (9.80, 3.48), (11.80, 4.78), bg: white, c: purp, [
    #tiny[*子智能体 1*\ 独立跑 10 轮\ 消耗 24K 日志\ 完结销毁窗口]
  ])
  unit(draw, (12.00, 3.48), (14.00, 4.78), bg: white, c: purp, [
    #tiny[*子智能体 2*\ 独立跑 10 轮\ 搜索百份文件\ 完结销毁窗口]
  ])

  line((10.80, 3.48), (10.80, 3.15), stroke: 0.75pt + purp, mark: arrow(purp))
  line((13.00, 3.48), (13.00, 3.15), stroke: 0.75pt + purp, mark: arrow(purp))
  unit(draw, (9.95, 2.66), (13.85, 3.15), bg: purp.lighten(92%), c: purp, [
    #tiny[各仅回传 *300 词元* 结构化结论]
  ])

  unit(draw, (9.80, 0.22), (14.00, 2.48), bg: white, c: warn, [
    #small[*词元节省与并发协调边界*]\
    #tiny[4 子任务实测省去 *72.6%* 累计输入词元\ 层级委派、交接路由与交叉审查并存\ 并发写共享代码库或数据库须加 5.1.4\ 互斥锁、工作区隔离与对话预算上限]
  ])
})
