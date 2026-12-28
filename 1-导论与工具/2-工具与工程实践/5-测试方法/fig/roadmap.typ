// 1.2.5 测试方法开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*本节起点与核心追问*\
      #small[软硬件系统如何在交付上线与芯片流片前，以可控成本主动构造激励与预言来暴露潜伏缺陷]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、本质与经济学], [*因果链与测试金字塔*],
      [缺陷错误与外部失效链 \ 迪杰斯特拉证伪边界 \ 测试金字塔与成本权衡]),
    (1 * (bw + gap), [二、结构化与覆盖], [*控制流与依赖隔离*],
      [等价类划分与边界值 \ 语句分支与路径覆盖率 \ 桩件模拟对象确定隔离]),
    (2 * (bw + gap), [三、自动激励生成], [*性质收缩与灰盒模糊*],
      [代数不变量与随机生成 \ 失败用例自动贪心收缩 \ 边命中反馈灰盒模糊]),
    (3 * (bw + gap), [四、软硬协同验证], [*差分测试与协同锁步*],
      [无显式公式的交叉预言 \ 黄金参考模型对比待测 \ 提交级寄存器异常核验]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([充分\ 度量], [突破\ 盲区], [交叉\ 预言])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[贯通软硬件工程闭环])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接全书工程实践与硬件设计主线*\
      #small[联动持续集成回归防线（第 1.2.3 节）、根因调试（第 1.2.4 节）、模拟器（第 1.2.6 节）与处理器验证（第 3.6.3 节）]],
    new: false, w: 0.85pt)
})
