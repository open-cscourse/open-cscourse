// 4.3.7 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部承接横幅
  unit(draw, (0.0, 3.25), (14.0, 3.95),
    [#small[*承接 4.3.1 远程过程调用、4.3.2 全局快照与 4.3.6 分布式文件系统*，在数千台商用服务器上实现高吞吐并行计算与轻量容错]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  // 五个核心推演板块（每框宽 2.52 cm，每行不超过 9 个汉字）
  unit(draw, (0.00, 1.05), (2.52, 2.90),
    [*一、批处理编程*\ #tiny[移动计算就近读块]\ #tiny[映射混洗与归约]\ #tiny[内存弹性数据集]],
    bg: white)

  unit(draw, (2.87, 1.05), (5.39, 2.90),
    [*二、执行与容错*\ #tiny[全对全拉取归并]\ #tiny[本地与全局重算]\ #tiny[推测执行防慢点]],
    new: true)

  unit(draw, (5.74, 1.05), (8.26, 2.90),
    [*三、依赖与谱系*\ #tiny[粗粒度转换谱系]\ #tiny[窄依赖单机流水]\ #tiny[宽依赖切分阶段]],
    new: true)

  unit(draw, (8.61, 1.05), (11.13, 2.90),
    [*四、通用计算图*\ #tiny[通用有向数据流]\ #tiny[动态任务与实例]\ #tiny[异构智能工作流]],
    new: true)

  unit(draw, (11.48, 1.05), (14.00, 2.90),
    [*五、有状态流计算*\ #tiny[事件时间水位线]\ #tiny[滚动与滑动窗口]\ #tiny[异步屏障快照点]],
    bg: okc.lighten(90%), c: okc)

  line((2.52, 1.97), (2.87, 1.97), stroke: 1.0pt + accent, mark: arrow(accent))
  line((5.39, 1.97), (5.74, 1.97), stroke: 1.0pt + accent, mark: arrow(accent))
  line((8.26, 1.97), (8.61, 1.97), stroke: 1.0pt + accent, mark: arrow(accent))
  line((11.13, 1.97), (11.48, 1.97), stroke: 1.0pt + accent, mark: arrow(accent))

  line((7.00, 3.25), (7.00, 2.92), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((12.74, 1.05), (12.74, 0.75), stroke: 0.9pt + okc, mark: arrow(okc))

  // 底部交接横幅
  unit(draw, (0.0, 0.05), (14.0, 0.75),
    [#small[*支撑下游生态*，对接 4.3.8 集群容器编排，以及第 8 章大规模预训练语料清洗（8.3.2）与强化学习推演训练调度（8.1.9）]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
