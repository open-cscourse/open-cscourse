// 7.2.3 动态异步队列气泡与整图下沉对比，以及 7.2 框架层向 7.3 AI 编译器层的交接边界。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部分 运行时调度时序对比
  rect((0.0, 2.70), (13.80, 5.75), radius: 0.12, fill: soft, stroke: 0.8pt + ink.lighten(30%))
  content((6.90, 5.44), [*小算子序列下的运行时调度对比（动态逐算子异步发射对比整图下沉连续发射）*])

  // 动态图主机受限时间线
  content((1.35, 4.92), [#tiny[*动态图 CPU 主机*]])
  unit(draw, (2.65, 4.68), (4.95, 5.15), [#tiny[解释分派 1]], bg: white, w: 0.6pt)
  unit(draw, (4.95, 4.68), (7.25, 5.15), [#tiny[解释分派 2]], bg: white, w: 0.6pt)
  unit(draw, (7.25, 4.68), (9.55, 5.15), [#tiny[解释分派 3]], bg: white, w: 0.6pt)
  unit(draw, (9.55, 4.68), (11.85, 5.15), [#tiny[解释分派 4]], bg: white, w: 0.6pt)

  content((1.35, 4.18), [#tiny[*动态图 设备流*]])
  unit(draw, (4.95, 3.94), (5.65, 4.41), [#tiny[核1]], new: true, w: 0.6pt)
  rect((5.65, 3.94), (7.25, 4.41), fill: warn.lighten(92%), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((6.45, 4.18), text(fill: warn)[#tiny[空闲气泡]])
  unit(draw, (7.25, 3.94), (7.95, 4.41), [#tiny[核2]], new: true, w: 0.6pt)
  rect((7.95, 3.94), (9.55, 4.41), fill: warn.lighten(92%), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((8.75, 4.18), text(fill: warn)[#tiny[空闲气泡]])
  unit(draw, (9.55, 3.94), (10.25, 4.41), [#tiny[核3]], new: true, w: 0.6pt)
  rect((10.25, 3.94), (11.85, 4.41), fill: warn.lighten(92%), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((11.05, 4.18), text(fill: warn)[#tiny[空闲气泡]])
  unit(draw, (11.85, 3.94), (12.55, 4.41), [#tiny[核4]], new: true, w: 0.6pt)

  // 整图下沉时间线
  content((1.35, 3.22), [#tiny[*整图下沉执行*]])
  unit(draw, (2.65, 2.95), (3.85, 3.48), [#tiny[单次触发]], bg: okc.lighten(88%), c: okc, w: 0.6pt)
  unit(draw, (3.85, 2.95), (4.55, 3.48), [#tiny[核1]], new: true, w: 0.6pt)
  unit(draw, (4.55, 2.95), (5.25, 3.48), [#tiny[核2]], new: true, w: 0.6pt)
  unit(draw, (5.25, 2.95), (5.95, 3.48), [#tiny[核3]], new: true, w: 0.6pt)
  unit(draw, (5.95, 2.95), (6.65, 3.48), [#tiny[核4]], new: true, w: 0.6pt)
  content((10.20, 3.22), [#tiny[消除主机发射气泡，但各核之间仍读写片外显存]])

  // 下半部分 7.2 与 7.3 职责解耦交接
  rect((0.0, 0.0), (13.80, 2.40), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((6.90, 2.10), [*从框架捕获图到编译器改写与融合的分层职责交接*])

  unit(draw, (0.22, 0.22), (4.35, 1.78),
    [*7.2 深度学习框架层*\ #tiny[张量模块编排与多设备分派]\ #tiny[自动微分构造前反向求导图]\ #tiny[守卫图捕获与副作用函数化]],
    bg: white)

  unit(draw, (4.82, 0.22), (8.98, 1.78),
    [*层间交接契约（图级 IR）*\ #tiny[无隐藏副作用的有向无环图]\ #tiny[显式标注算子语义及静态或]\ #tiny[符号张量形状、步长与类型]],
    new: true)

  unit(draw, (9.45, 0.22), (13.58, 1.78),
    [*7.3 AI 编译器层*\ #tiny[代数简化与子图改写（7.3.2）]\ #tiny[算子融合与内存规划（7.3.3）]\ #tiny[循环与块层代码生成（7.3.4 至 7.3.5）]],
    bg: okc.lighten(90%), c: okc)

  line((4.35, 1.00), (4.82, 1.00), stroke: 1.0pt + accent, mark: arrow(accent))
  line((8.98, 1.00), (9.45, 1.00), stroke: 1.0pt + okc, mark: arrow(okc))
})
