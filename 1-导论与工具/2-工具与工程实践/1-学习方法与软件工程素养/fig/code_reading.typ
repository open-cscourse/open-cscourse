#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (1.0, 5.30), (16.0, 6.40),
    [*十万行系统源码阅读* #small[摒弃逐行顺读，带具体问题双轨切入]],
    bg: grey, c: ink)

  boxnode(draw, (0.3, 3.65), (8.0, 4.85),
    [*轨道一 追踪入口主循环*\ #small[从 `main` 或单测锚定起点]],
    bg: accent.lighten(92%), c: accent)

  line((4.15, 3.65), (4.15, 3.15), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (0.3, 1.95), (8.0, 3.15),
    [*剪枝提取主干调用链*\ #small[略过日志分支，画 3 至 5 层主干]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (9.0, 3.65), (16.7, 4.85),
    [*轨道二 锁定核心数据结构*\ #small[找出承载全局状态的中心结构体]],
    bg: okcol.lighten(91%), c: okcol)

  line((12.85, 3.65), (12.85, 3.15), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (9.0, 1.95), (16.7, 3.15),
    [*梳理字段读写生命周期*\ #small[检索关键字段在何处创建与改写]],
    bg: okcol.lighten(91%), c: okcol)

  line((4.15, 1.95), (6.5, 1.35), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.85, 1.95), (10.5, 1.35), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (1.0, 0.20), (16.0, 1.35),
    [*双轨交汇验证* #small[在控制流修改核心状态的交汇处加断言实证]],
    bg: accent.lighten(91%), c: ink)
})
