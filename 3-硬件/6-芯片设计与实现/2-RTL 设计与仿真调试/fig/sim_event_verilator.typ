// 3.6.2 SystemVerilog 分层事件队列与事件驱动对比周期编译型仿真器架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 同一仿真时刻 t 的分层事件调度队列 (0 .. 6.70)
  rect((0, 0.10), (6.70, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.35, 6.22), anchor: "center", [*同一仿真时刻分层事件调度队列（IEEE 1800）*])

  unit(draw, (0.30, 4.74), (6.40, 5.88),
    [*1. 主动事件区（Active Region）*\ #tiny[求值连续赋值、`always_comb` 与阻塞赋值 `=`\ 读取沿前旧态计算非阻塞赋值 `<=` 右端表达式]],
    new: true)

  unit(draw, (0.30, 3.58), (6.40, 4.46),
    [*2. 非主动事件区（Inactive `#0` Region）*\ #tiny[处理显式零延时挂起事件（可综合代码严禁使用）]],
    bg: white, c: ink)

  unit(draw, (0.30, 2.16), (6.40, 3.30),
    [*3. 非阻塞赋值更新区（NBA Region）*\ #tiny[统一将暂存新值写回 `<=` 左端时序寄存器\ 若触发下游组合敏感表则回环至主动区继续收敛]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.30, 0.98), (6.40, 1.88),
    [*4. 观察与延后采样区（Observed / Postponed）*\ #tiny[本时刻信号彻底稳定，执行断言核验与波形采样]],
    bg: warn.lighten(92%), c: warn)

  line((3.35, 4.74), (3.35, 4.46), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.35, 3.58), (3.35, 3.30), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.35, 2.16), (3.35, 1.88), stroke: 0.8pt + okcol, mark: arrow(okcol))

  content((3.35, 0.54), anchor: "center",
    tiny(text(fill: accent)[*读写阶段隔离，令 `<=` 结果独立于进程调度次序*]))

  // 右栏 事件驱动四值仿真器 vs 周期精确编译型仿真器 (6.96 .. 14.20)
  rect((6.96, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.58, 6.22), anchor: "center", [*事件驱动四值仿真器对比周期精确编译引擎*])

  // 上框 事件驱动四值仿真器
  rect((7.18, 3.46), (13.98, 5.88), radius: 0.10, fill: white, stroke: 0.85pt + warn)
  content((10.58, 5.62), anchor: "center", small(text(fill: warn)[*事件驱动四值仿真器（VCS / Xcelium / Icarus）*]))

  unit(draw, (7.36, 4.26), (9.40, 5.34),
    [*四值信号网*\ #tiny[`0` / `1` / `X` / `Z`\ 含皮秒级时序]], bg: warn.lighten(92%), c: warn)
  unit(draw, (9.68, 4.26), (11.72, 5.34),
    [*全局时间轮*\ #tiny[动态入队出队\ 仅跳变时求值]], bg: white, c: ink)
  unit(draw, (12.00, 4.26), (13.80, 5.34),
    [*签核高精度*\ #tiny[追踪 `X` 传播\ 反标 `SDF` 网表]], bg: okcol.lighten(90%), c: okcol)

  line((9.40, 4.80), (9.68, 4.80), stroke: 0.8pt + warn, mark: arrow(warn))
  line((11.72, 4.80), (12.00, 4.80), stroke: 0.8pt + ink, mark: arrow(ink))
  content((10.58, 3.82), anchor: "center", tiny[动态队列与分支跳转开销大，大型芯片吞吐常处千赫兹级])

  // 下框 双值周期编译型仿真器 Verilator
  rect((7.18, 0.28), (13.98, 3.22), radius: 0.10, fill: white, stroke: 0.85pt + accent)
  content((10.58, 2.96), anchor: "center", small(text(fill: accent)[*双值周期编译型仿真器（开源 Verilator）*]))

  unit(draw, (7.36, 1.62), (9.40, 2.68),
    [*静态拓扑排序*\ #tiny[编译期排定全网\ 组合求值顺序]], new: true)
  unit(draw, (9.68, 1.62), (11.72, 2.68),
    [*直译 C++ 类*\ #tiny[折叠为 `0`/`1` 双值\ 零事件队列开销]], new: true)
  unit(draw, (12.00, 1.62), (13.80, 2.68),
    [*多线程快跑*\ #tiny[速度提升一至两\ 个数量级跑系统]], bg: okcol.lighten(90%), c: okcol)

  line((9.40, 2.15), (9.68, 2.15), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.72, 2.15), (12.00, 2.15), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.36, 0.42), (13.80, 1.40),
    tiny[省略子周期门级延迟与四值 `X` 传播\ 支持随机化初值辅助暴露寄存器漏复位隐患],
    bg: grey.lighten(40%), c: ink.lighten(30%))
})
