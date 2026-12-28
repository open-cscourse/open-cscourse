// 4.3.7 通用分布式数据流图与 Ray 动态任务及有状态 Actor 混合模型对比图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左半栏 Dryad / Naiad 通用数据流图 (宽 6.55 cm)
  rect((0.0, 0.10), (6.55, 5.65), radius: 0.12, fill: soft, stroke: 0.75pt + ink.lighten(25%))
  content((3.275, 5.35), [#small[*通用有向数据流图（Dryad 与 Naiad）*]])

  unit(draw, (0.25, 4.15), (2.15, 4.95), [#tiny[输入源 A\ 批量分区流]], bg: white)
  unit(draw, (0.25, 3.00), (2.15, 3.80), [#tiny[输入源 B\ 批量分区流]], bg: white)

  unit(draw, (2.62, 3.55), (4.42, 4.45), [#tiny[双流连接算子\ 任意通信通道]], new: true)
  unit(draw, (4.82, 3.55), (6.32, 4.45), [#tiny[迭代不动点\ 增量更新]], bg: accent.lighten(88%), c: accent)

  line((2.15, 4.55), (2.62, 4.15), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.15, 3.40), (2.62, 3.85), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.42, 4.00), (4.82, 4.00), stroke: 0.8pt + accent, mark: arrow(accent))

  // Naiad 逻辑时间戳循环回边
  line((5.57, 3.55), (5.57, 2.68), (3.52, 2.68), (3.52, 3.55),
    stroke: (paint: amber, thickness: 0.85pt, dash: "dashed"), mark: arrow(amber))
  content((3.75, 2.40), [#tiny[携带 `(纪元, 轮次)` 逻辑时间戳的循环边]])

  // 左下卡片 (宽 6.07 cm，每行 <= 21 汉字，高 1.75 cm)
  unit(draw, (0.25, 0.30), (6.32, 2.05),
    [#small[*模型特征与适用边界*]\ #tiny[突破固定两阶段拓扑，支持多表连接与图内循环]\ #tiny[执行拓扑预先静态确定，算子无跨调用可变状态]],
    bg: white, c: ink.lighten(30%), w: 0.65pt)

  // 右半栏 Ray 动态任务与有状态 Actor 混合架构 (宽 7.05 cm)
  rect((6.95, 0.10), (14.00, 5.65), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((10.475, 5.35), [#small[*Ray 动态任务与有状态 Actor 混合模型*]])

  // 无状态 Remote Task (宽 2.22 cm <= 7 汉字，高 1.22 cm 容纳 3 行)
  unit(draw, (7.16, 3.78), (9.38, 5.00),
    [#tiny[*无状态远程任务*\ CPU 异构分词\ 动态异步派生]], bg: white, c: accent)

  // 共享内存对象库 (宽 2.10 cm <= 7 汉字，高 1.22 cm 容纳 3 行)
  unit(draw, (9.68, 3.78), (11.78, 5.00),
    [#tiny[*共享内存对象库*\ 产出 `ObjectRef`\ 按对象谱系重算]], new: true)

  // 有状态 Actor (宽 1.72 cm <= 6 汉字，高 2.68 cm 容纳 5 行)
  unit(draw, (12.08, 2.32), (13.80, 5.00),
    [#tiny[*有状态 Actor*\ 常驻 GPU 显存\ 持可变权重\ 或推演环境\ 串行调方法]], bg: okc.lighten(88%), c: okc)

  // 混合编排闭环 (宽 4.62 cm，每行 <= 16 汉字，高 1.22 cm 容纳 3 行)
  unit(draw, (7.16, 2.32), (11.78, 3.52),
    [#tiny[*异构混合编排闭环*\ CPU 清洗任务对接 GPU 推理 Actor\ 衔接 8.3.2 数据与 8.1.9 强化学习]],
    bg: white, c: okc)

  line((9.38, 4.39), (9.68, 4.39), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.78, 4.39), (12.08, 4.39), stroke: 0.8pt + okc, mark: arrow(okc))
  line((12.08, 2.92), (11.78, 2.92), stroke: 0.8pt + okc, mark: arrow(okc))

  // 右下调度卡片 (宽 6.64 cm，每行 <= 23 汉字，高 1.75 cm)
  unit(draw, (7.16, 0.30), (13.80, 2.05),
    [#small[*两层去中心化高吞吐调度架构*]\ #tiny[本地调度器（Raylet）优先本机派发，满载向对等溢出]\ #tiny[全局控制存储（GCS）托管元数据，消除单点调度瓶颈]],
    bg: white, c: accent, w: 0.7pt)
})
