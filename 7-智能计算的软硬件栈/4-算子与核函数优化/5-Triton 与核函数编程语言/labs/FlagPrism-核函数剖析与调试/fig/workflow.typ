// FlagPrism 双工具（Profiler 与 Debugger）在天数智芯 BI-V150 上的工作机制对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  unit(draw, (0, 5.85), (W, 6.80),
    [*待测 Triton 核函数与实验底座（FlagTree 0.7.1a1 + 天数智芯 BI-V150 / CoreX 4.5.0）*\
     #small[`vector_add_kernel`（访存受限）、`rmsnorm_kernel`（含归约计算）与 `buggy_kernel`（异常注入）]],
    new: false, bg: grey.lighten(35%), w: 0.85pt)

  // 左栏：Profiler
  rect((0, 0.55), (6.85, 5.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.42, 5.12), anchor: "center", text(fill: accent)[*第一部分 FlagPrism Profiler（宏观剖析）*])

  unit(draw, (0.35, 3.70), (6.50, 4.78),
    tiny[*外部进程包裹启动*\ `flagtree-profiler --ixkn -b iluvatar`\ 进程启动时挂载 `ixkn-cli` 硬件重放探针], new: true, w: 0.8pt)
  line((3.42, 3.70), (3.42, 3.35), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.35, 2.25), (6.50, 3.33),
    tiny[*核函数多次重放与双路汇聚*\ 合并脚本指标与重放指标至 `.hatchet`\ 成功完成时进程退出码亦固定为 `245`],
    bg: white, c: accent, w: 0.75pt)
  line((3.42, 2.25), (3.42, 1.90), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.35, 0.80), (6.50, 1.88),
    tiny[*终端树状检视*\ `flagtree-profiler-viewer --list / -m`\ 区分主机发射耗时与核内指令访存字节],
    bg: white, c: accent, w: 0.75pt)

  // 右栏：Debugger
  let dx = 7.35
  rect((dx, 0.55), (W, 5.45), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.42, 5.12), anchor: "center", text(fill: warn)[*第二部分 FlagPrism Debugger（核内排错）*])

  unit(draw, (dx + 0.35, 3.70), (dx + 6.50, 4.78),
    tiny[*编译期核内插桩（无需外部包裹）*\ 核内标记 `ftl.debug_collect_start/end`\ 直接用普通 `python3.12` 运行目标脚本],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)
  line((dx + 3.42, 3.70), (dx + 3.42, 3.35), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (dx + 0.35, 2.25), (dx + 6.50, 3.33),
    tiny[*两级粒度按需采集*\ 一级记录每条语句统计量与连续访存摘要\ 二级将每通道数值与地址转储为 `.npy`],
    bg: white, c: warn, w: 0.75pt)
  line((dx + 3.42, 2.25), (dx + 3.42, 1.90), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (dx + 0.35, 0.80), (dx + 6.50, 1.88),
    tiny[*逐语句溯源与通道定位*\ 先由一级报告锁定产生 `inf`/`nan` 的语句\ 再用 NumPy 读二级转储锁定出错通道下标],
    bg: white, c: warn, w: 0.75pt)

  line((3.42, 5.85), (3.42, 5.45), stroke: 0.85pt + ink, mark: arrow(ink))
  line((dx + 3.42, 5.85), (dx + 3.42, 5.45), stroke: 0.85pt + ink, mark: arrow(ink))

  content((W / 2, 0.16), anchor: "center",
    small[Profiler 回答“哪个核函数慢、搬了多少字节”，Debugger 回答“核内哪条语句、哪个通道算出了异常值”])
})
