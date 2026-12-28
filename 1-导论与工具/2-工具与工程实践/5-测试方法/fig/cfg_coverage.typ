// 控制流图覆盖率盲区反例与 Stub/Mock 依赖隔离结构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：100% 语句覆盖仍漏掉边界分支的反例 CFG
  rect((0, 0.15), (7.35, 5.95), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.68, 5.62), anchor: "center", [*100% 语句覆盖漏检隐式分支与除零边界*])

  unit(draw, (1.80, 4.54), (5.55, 5.28),
    tiny[*判定 1 `requests > limit`*\ 常规用例 `req=12, lim=10`],
    new: true, w: 0.82pt)

  unit(draw, (0.24, 3.25), (3.52, 4.02),
    tiny[*真分支（已覆盖）*\ 语句 `requests = limit`],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (3.84, 3.25), (7.12, 4.02),
    tiny[*隐式假分支（未覆盖）*\ 无 `else` 行，语句统计不报警],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (1.80, 1.98), (5.55, 2.75),
    tiny[*判定 2 `bonus and win > 0`*\ 用例 `bonus=True, win=4`],
    new: true, w: 0.82pt)

  unit(draw, (0.24, 0.72), (3.52, 1.50),
    tiny[*真分支已跑（100% 行）*\ 累加配额后按 `win=4` 整除],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (3.84, 0.72), (7.12, 1.50),
    tiny[*漏检假分支 `win == 0`*\ 落入 `requests // win` 除零],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((2.80, 4.54), (1.88, 4.04), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((4.55, 4.54), (5.48, 4.04), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((1.88, 3.25), (2.80, 2.77), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((5.48, 3.25), (4.55, 2.77), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((2.80, 1.98), (1.88, 1.52), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((4.55, 1.98), (5.48, 1.52), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))

  content((3.68, 0.36), anchor: "center", tiny[单条绿色路径跑满全部源码行，分支覆盖却仅 50%（2/4）])

  // 右栏：Stub 与 Mock 外部依赖隔离
  rect((7.65, 0.15), (W, 5.95), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((10.92, 5.62), anchor: "center", text(fill: accent)[*桩件（Stub）与模拟对象（Mock）依赖隔离*])

  unit(draw, (9.10, 4.48), (12.75, 5.25),
    tiny[*单元测试驱动用例*\ 注入固定激励并核验返回断言],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (9.10, 2.76), (12.75, 3.88),
    tiny[*待测核心逻辑单元*\ 纯确定性状态计算与分支决策\ 剥离真实网络与物理时钟依赖],
    new: true, w: 0.88pt)

  unit(draw, (7.84, 0.86), (10.80, 2.04),
    tiny[*测试桩件（Stub）*\ 替代真实时钟或远端查询\ 返回预置固定时间与配额],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (11.04, 0.86), (14.00, 2.04),
    tiny[*模拟对象（Mock）*\ 替代数据库或外部告警端\ 记录调用序列与参数供核验],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  line((10.92, 4.48), (10.92, 3.90), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.32, 2.06), (9.95, 2.74), stroke: 0.85pt + accent, mark: arrow(accent))
  content((8.82, 2.40), anchor: "center", tiny(text(fill: accent)[受控输入]))

  line((11.90, 2.74), (12.52, 2.06), stroke: 0.85pt + warn, mark: arrow(warn))
  content((13.02, 2.40), anchor: "center", tiny(text(fill: warn)[捕获调用]))

  content((10.92, 0.40), anchor: "center", tiny[消除网络抖动与时间漂移引发的偶发失效（Flaky Test）])
})
