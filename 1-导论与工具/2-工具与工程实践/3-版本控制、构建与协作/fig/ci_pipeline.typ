// 拉取请求、隔离容器持续集成门禁与异步同行代码评审流水线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左上 特性分支
  unit(draw, (0.0, 3.35), (3.6, 5.25),
    small[*短周期特性分支*\ 单一职责原子提交\ 预提交自动格式化], bg: white, c: ink)

  line((3.6, 4.30), (4.5, 4.30), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.05, 4.70), anchor: "center", tiny[PR])

  // 右上 干净容器 CI 三道门禁
  rect((4.5, 2.95), (16.6, 5.85), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(95%))
  content((10.55, 5.48), anchor: "center", small(text(fill: accent)[*干净容器持续集成自动门禁*]))

  unit(draw, (4.8, 3.30), (8.3, 4.95),
    small[*1. 静态检查*\ 语法树扫描\ `-Werror` 零警告], new: true)

  unit(draw, (8.8, 3.30), (12.3, 4.95),
    small[*2. 隔离构建*\ 锁文件还原\ 跨平台矩阵], new: true)

  unit(draw, (12.8, 3.30), (16.3, 4.95),
    small[*3. 回归测试*\ 单元与集成\ 内存越界检查], new: true)

  line((8.3, 4.12), (8.8, 4.12), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.3, 4.12), (12.8, 4.12), stroke: 0.8pt + accent, mark: arrow(accent))

  // 下排 红灯阻断、同行评审、受保护主干
  unit(draw, (0.0, 0.45), (4.8, 1.95),
    small[*红灯阻断反馈*\ 失败禁合入并回传日志], bg: bad.lighten(92%), c: bad)

  unit(draw, (5.8, 0.45), (10.9, 1.95),
    small[*同行代码评审*\ 审查契约与并发安全], bg: white, c: accent)

  unit(draw, (11.9, 0.45), (16.6, 1.95),
    small[*受保护主干 `main`*\ 绿灯获批后原子合入], bg: okc.lighten(90%), c: okc)

  line((6.5, 2.95), (2.8, 1.95), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  line((1.8, 1.95), (1.8, 3.35), stroke: 0.8pt + bad, mark: arrow(bad))
  content((1.0, 2.65), anchor: "center", tiny(text(fill: bad)[修复]))

  line((14.5, 2.95), (8.6, 1.95), stroke: 0.85pt + okc, mark: arrow(okc))
  content((13.2, 2.22), anchor: "center", tiny(text(fill: okc)[门禁全绿]))

  line((10.9, 1.20), (11.9, 1.20), stroke: 0.85pt + okc, mark: arrow(okc))
})
