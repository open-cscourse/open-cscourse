// 分离读写队列、页管理策略与 FR-FCFS 控制器重排架构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上部：片上内存控制器流水线
  rect((0, 3.3), (17.6, 6.8), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.8, 6.4), anchor: "center", text(fill: accent, weight: "bold")[片上内存控制器分离队列与写排空流水线])

  unit(draw, (0.4, 3.7), (3.5, 5.95),
    small[地址映射器\ 译出通道、体组\ 存储体与行列],
    bg: white, c: ink)

  unit(draw, (4.0, 4.92), (8.7, 6.04),
    small[读队列（关键路径优先）],
    new: true)

  unit(draw, (4.0, 3.62), (8.7, 4.74),
    small[写队列（80%–30% 水位排空）],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (9.3, 3.7), (13.4, 5.95),
    small[FR-FCFS 调度器\ 1. 行缓冲命中优先\ 2. 时序就绪命令次之\ 3. 最早到达先服务],
    new: true, w: 0.9pt)

  unit(draw, (14.1, 3.7), (17.2, 5.95),
    small[命令发生器\ 核验 $t_("RCD")$/$t_("RAS")$\ 开放页或关闭页],
    bg: white, c: ink)

  line((3.5, 5.48), (4.0, 5.48), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.5, 4.18), (4.0, 4.18), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.7, 5.48), (9.3, 5.15), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.7, 4.18), (9.3, 4.50), stroke: 0.85pt + bad, mark: arrow(bad))
  line((13.4, 4.82), (14.1, 4.82), stroke: 0.9pt + accent, mark: arrow(accent))

  // 下部：交替异行请求下 FCFS 颠簸与 FR-FCFS 重排对比
  rect((0, 0.2), (17.6, 3.0), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((8.8, 2.62), anchor: "center", text(weight: "bold")[交替访问 Row 0 与 Row 7 的队列重排收益])

  unit(draw, (0.4, 0.50), (8.5, 2.24),
    small[严格 FCFS：`R0, R7, R0, R7, R0, R7`\ 每拍均触发行冲突颠簸，共 258 周期],
    bg: bad.lighten(92%), c: bad)

  line((8.5, 1.37), (9.1, 1.37), stroke: 0.95pt + okcol, mark: arrow(okcol))

  unit(draw, (9.1, 0.50), (17.2, 2.24),
    small[FR-FCFS 重排：`R0, R0, R0 -> R7, R7, R7`\ 同页聚拢命中，仅一次切换，缩至 82 周期],
    bg: okcol.lighten(91%), c: okcol)
})
