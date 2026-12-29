// 测试金字塔的速度-隔离度分层与缺陷逃逸修复代价对比图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：测试金字塔
  rect((0, 0.2), (9.0, 6.5), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.5, 6.02), anchor: "center", text(fill: accent)[测试金字塔配比与隔离粒度])

  unit(draw, (2.1, 4.30), (6.9, 5.55),
    tiny[端到端测试 (10%)\ 全栈链路，秒至分钟级],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (1.2, 2.65), (7.8, 3.90),
    tiny[集成契约测试 (20%)\ 跨模块协议，毫秒级],
    bg: white, c: accent)

  unit(draw, (0.35, 1.00), (8.65, 2.25),
    tiny[隔离单元测试 (70% 基座)\ 单模块断言，微秒级定位],
    new: true)

  content((4.5, 0.54), anchor: "center", tiny[越向下越快、定位越准])

  // 右栏：缺陷逃逸成本阶梯
  rect((9.5, 0.2), (17.3, 6.5), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((13.4, 6.02), anchor: "center", [缺陷逃逸与修复成本])

  unit(draw, (9.9, 4.30), (16.9, 5.55),
    tiny[线上或流片后暴露\ 停机或百万美元重投片],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (9.9, 2.65), (16.9, 3.90),
    tiny[系统联调暴露\ 跨团队排查数天],
    bg: white, c: accent)

  unit(draw, (9.9, 1.00), (16.9, 2.25),
    tiny[本地单测拦截\ 秒级反馈，数分钟修复],
    bg: okcol.lighten(92%), c: okcol)

  line((13.4, 2.28), (13.4, 2.62), stroke: 0.85pt + accent, mark: arrow(accent))
  line((13.4, 3.93), (13.4, 4.27), stroke: 0.85pt + bad, mark: arrow(bad))
  content((13.4, 0.54), anchor: "center", tiny[回归网将缺陷拦在底层])
})
