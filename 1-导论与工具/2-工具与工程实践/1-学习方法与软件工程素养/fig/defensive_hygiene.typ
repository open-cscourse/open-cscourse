#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.2, 2.15), (5.4, 5.20),
    [*1. 尽早失败防御断言*\ #small[入口校验前置契约\ 拒绝静默吞掉异常\ 阻断脏数据向后扩散]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (6.0, 2.15), (11.2, 5.20),
    [*2. 确定性可复现日志*\ #small[固定伪随机种子\ 记录提交哈希与参数\ 支持故障现场一键重放]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (11.8, 2.15), (17.0, 5.20),
    [*3. 渐进式重构卫生*\ #small[结构清理与新功能分离\ 命名携带明确物理单位\ 每步重构后跑全量测试]],
    bg: accent.lighten(92%), c: accent)

  line((2.8, 2.15), (2.8, 1.50), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((8.6, 2.15), (8.6, 1.50), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((14.4, 2.15), (14.4, 1.50), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.2, 0.25), (17.0, 1.50),
    [*高可维护性主干* #small[异常在第一现场暴露，性能数据可独立复核，架构演进零回归破坏]],
    bg: okcol.lighten(91%), c: okcol)
})
