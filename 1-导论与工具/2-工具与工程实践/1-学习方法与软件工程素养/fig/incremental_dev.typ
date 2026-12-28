// 1.2.1 一次性大爆炸集成与小步垂直切片增量开发对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左面板 一次性大爆炸集成 (0 .. 6.85)
  rect((0, 0.15), (6.85, 5.85), radius: 0.12, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((3.42, 5.50), anchor: "center", text(fill: warn)[*一次性大爆炸集成（Big-Bang）*])

  // 4 个未单独验证的孤立模块横向排列
  let mw = 1.42
  for i in range(4) {
    let x = 0.30 + i * 1.58
    unit(draw, (x, 4.02), (x + mw, 5.10),
      tiny[*模块 #(i + 1)*\ 孤立编写\ 未经联调],
      bg: white, c: warn, w: 0.75pt)
    line((x + mw / 2, 4.02), (3.42, 3.22), stroke: 0.75pt + warn, mark: arrow(warn))
  }

  unit(draw, (0.45, 2.15), (6.40, 3.20),
    [*截止前夕一次性拼装 $k$ 个模块*\
      #tiny[多处接口错位与隐藏状态缺陷同时爆发]],
    bg: warn.lighten(86%), c: warn, w: 0.85pt)

  line((3.42, 2.15), (3.42, 1.65), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0.45, 0.40), (6.40, 1.62),
    [*故障定位组合爆炸 $O(2^k)$*\
      #tiny[$k$ 个模块存在 $2^k - 1$ 种嫌疑交互子集\ 错误长距离传播，难以剥离最小触发源]],
    bg: white, c: warn, w: 0.8pt)

  // 右面板 小步垂直切片增量开发 (7.35 .. 14.20)
  rect((7.35, 0.15), (W, 5.85), radius: 0.12, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((10.77, 5.50), anchor: "center", text(fill: accent)[*小步垂直切片增量开发（Incremental）*])

  // 阶梯式演进 3 步 + 底部结论
  unit(draw, (7.75, 4.22), (13.80, 5.10),
    [*切片 1 端到端最小可行骨架*\
      #tiny[首日打通最简输入到输出闭环并配自动测试]],
    new: true, w: 0.8pt)
  line((10.77, 4.22), (10.77, 3.85), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.75, 2.95), (13.80, 3.83),
    [*切片 2 增量叠加单条新特性*\
      #tiny[仅改动几十行代码，立即重跑全量回归测试]],
    new: true, w: 0.8pt)
  line((10.77, 2.95), (10.77, 2.58), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.75, 1.68), (13.80, 2.56),
    [*切片 $k$ 持续小步演进与快照*\
      #tiny[主干时刻保持可编译可运行，随时可安全回退]],
    new: true, w: 0.8pt)
  line((10.77, 1.68), (10.77, 1.32), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (7.75, 0.40), (13.80, 1.30),
    [*单步故障隔离范围恒为 $O(1)$*\
      #tiny[一旦报错，根因严格锁定在刚引入的单个切片内]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)
})
