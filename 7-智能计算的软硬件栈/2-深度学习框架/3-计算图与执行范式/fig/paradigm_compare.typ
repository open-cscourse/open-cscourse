// 7.2.3 命令式动态图与声明式静态图的构图和执行机制对比（含数据依赖边与控制依赖边）。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 命令式动态图
  rect((0.0, 0.0), (6.70, 5.45), radius: 0.12, fill: soft, stroke: 0.8pt + ink.lighten(30%))
  content((3.35, 5.12), [*命令式动态图（按运行定义 Define-by-Run）*])

  unit(draw, (0.25, 3.80), (6.45, 4.72),
    [#small[*宿主逐条求值*（如 `h = x @ w`）]\ #tiny[立即经分派启动核函数，并同步挂载求导节点]],
    bg: white)

  unit(draw, (0.25, 2.60), (6.45, 3.52),
    [#small[*原生宿主控制流*（如 `if flag` 与 `while`）]\ #tiny[解释器直读真值进入分支，支持标准断点逐行检视]],
    bg: white)

  unit(draw, (0.25, 1.40), (6.45, 2.32),
    [#small[*瞬态图随步销毁*（调用 `loss.backward()` 后）]\ #tiny[反向完成后立即释放求导图，下一步重新解释建图]],
    bg: white)

  line((3.35, 3.80), (3.35, 3.52), stroke: 0.9pt + ink, mark: arrow(ink))
  line((3.35, 2.60), (3.35, 2.32), stroke: 0.9pt + ink, mark: arrow(ink))

  unit(draw, (0.25, 0.22), (6.45, 1.12),
    [#tiny[*核心权衡在于开发调试直观且天然兼容宿主动态结构*]\ #tiny[但算子发射时看不到未执行的后续节点，缺乏全局整图视野]],
    bg: warn.lighten(93%), c: warn, w: 0.7pt)

  // 右栏外框 声明式静态图
  rect((7.10, 0.0), (13.80, 5.45), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((10.45, 5.12), [*声明式静态图（先定义后运行 Define-and-Run）*])

  // 阶段一 符号构图期（展示数据依赖实线与控制依赖虚线）
  rect((7.35, 2.68), (13.55, 4.72), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((10.45, 4.44), [#small[*阶段一、符号构图期*（占位符运行一次组装整图）]])

  unit(draw, (7.55, 3.52), (8.95, 4.08), [#tiny[`x, w` 占位]], bg: grey, w: 0.6pt)
  unit(draw, (7.55, 2.82), (8.95, 3.36), [#tiny[`log` 副作用]], bg: warn.lighten(92%), c: warn, w: 0.6pt)
  unit(draw, (9.80, 3.18), (11.35, 3.92), [#tiny[`matmul`]\ #tiny[矩阵乘节点]], new: true, w: 0.7pt)
  unit(draw, (12.05, 3.18), (13.35, 3.92), [#tiny[`relu`]\ #tiny[输出节点]], new: true, w: 0.7pt)

  // 数据依赖边（实线）与控制依赖边（虚线）
  line((8.95, 3.80), (9.80, 3.66), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.36, 4.02), [#tiny[数据边]])
  line((8.95, 3.09), (9.80, 3.40), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((9.36, 2.92), text(fill: warn)[#tiny[控制边]])
  line((11.35, 3.55), (12.05, 3.55), stroke: 0.85pt + accent, mark: arrow(accent))

  line((10.45, 2.68), (10.45, 2.34), stroke: 0.95pt + accent, mark: arrow(accent))

  // 阶段二 会话执行期
  unit(draw, (7.35, 1.40), (13.55, 2.34),
    [#small[*阶段二、运行时执行期*（脱离解释器反复传入数据）]\ #tiny[执行死节点消除、算子融合与内存规划后高效运行]],
    new: true)

  unit(draw, (7.35, 0.22), (13.55, 1.12),
    [#tiny[*核心权衡在于拥有全局优化视野并可序列化独立部署*]\ #tiny[但构图与运行割裂，原生断点调试与动态分支受限]],
    bg: accent.lighten(92%), c: accent, w: 0.7pt)
})
