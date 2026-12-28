// 1.2.1 学习方法与软件工程素养开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 1.1 系统分层抽象与复杂性控制）*\
      #small[从编写百行语法练习迈向驾驭数万行软硬件系统，亟需科学的实验求证闭环与严密的软件工程纪律]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、求证与底线], [*科学学习与学术诚信*],
      [心智模型与受控实验 \ 一手规范手册与复现 \ 诚信红线与智能体边界]),
    (1 * (bw + gap), [二、定量与沟通], [*技术写作与工程表达*],
      [结论先行与约束前置 \ 对照基准与误差界定 \ 最小可复现示例提问]),
    (2 * (bw + gap), [三、隔离复杂度], [*抽象契约与增量开发*],
      [规格契约与表示独立 \ 表示不变量与深模块 \ 垂直切片与小步回归]),
    (3 * (bw + gap), [四、落地代码库], [*编写与阅读整洁代码*],
      [意图命名与单一职责 \ 防御式断言尽早暴露 \ 控制流状态双轨阅读]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([记录\ 协作], [契约\ 解耦], [编码\ 走读])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[指导全套开发工具链使用])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 1.2.2 至 1.2.6 开发工具与验证体系*\
      #small[本小节确立的短反馈求证与模块化契约思想，将在命令行、版本控制、调试、测试与模拟器中全面落地]],
    new: false, w: 0.85pt)
})
