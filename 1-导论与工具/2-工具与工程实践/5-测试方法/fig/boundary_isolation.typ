// 等价类划分、边界值紧贴探测与依赖注入替身隔离非确定性示意图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：等价类与边界值数轴探测
  rect((0, 4.25), (17.3, 6.95), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(58%))
  content((8.65, 6.52), anchor: "center", [等价类划分与边界值探测 (合法区间 `0 .. N-1`)])

  unit(draw, (0.45, 4.85), (4.55, 6.05),
    tiny[左非法区\ 越界点 `-1`],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (4.85, 4.85), (12.45, 6.05),
    tiny[合法等价类\ 边界 `0, 1`、代表点、`N-2, N-1`],
    bg: okcol.lighten(92%), c: okcol)

  unit(draw, (12.75, 4.85), (16.85, 6.05),
    tiny[右非法区\ 越界点 `N`],
    bg: bad.lighten(92%), c: bad)

  content((8.65, 4.52), anchor: "center", tiny[差一错误集中于分界两侧])

  // 下半部：Stub 与 Mock 依赖注入隔离
  rect((0, 0.2), (17.3, 3.85), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.65, 3.42), anchor: "center", text(fill: accent)[依赖注入测试替身隔离外部非确定性])

  unit(draw, (0.45, 1.10), (4.95, 2.80),
    tiny[桩件 `StubClock`\ 替代物理时钟\ 返回固定时间戳],
    bg: white, c: accent)

  unit(draw, (6.05, 1.10), (11.25, 2.80),
    tiny[待测速率守卫\ `guard_window_traffic`\ 纯内存确定性计算],
    new: true)

  unit(draw, (12.35, 1.10), (16.85, 2.80),
    tiny[模拟对象 `MockAlertSink`\ 替代外部告警端\ 记录调用供断言],
    bg: bad.lighten(93%), c: bad)

  line((4.98, 1.95), (6.02, 1.95), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.28, 1.95), (12.32, 1.95), stroke: 0.85pt + bad, mark: arrow(bad))
  content((8.65, 0.56), anchor: "center", tiny[根除时钟漂移与网络抖动引发的偶发失效])
})
