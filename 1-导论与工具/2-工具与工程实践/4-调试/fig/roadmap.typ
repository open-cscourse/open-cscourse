// 1.2.4 调试开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.10
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.14 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*问题起点（承接 1.1 系统分层与 1.2.1 至 1.2.3 开发编译链路）*\
      #small[编译通过仅代表语法合规，底层静态缺陷常历经数百万拍状态传播才引发崩溃，随机涂改代码只会掩盖根因]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、建立科学方法], [*因果链与二分策略*],
      [缺陷、污染与失效演化 \ 稳定复现与最小化输入 \ 状态流二分收缩边界]),
    (1 * (bw + gap), [二、观测单机状态], [*符号调试与动态消毒*],
      [调试符号与断点观察点 \ 栈回溯与核心转储验尸 \ 影子内存红区与边界跟踪]),
    (2 * (bw + gap), [三、攻克复杂环境], [*并发、内核与分布式*],
      [竞态检测与确定性重放 \ 虚拟机与远程串行协议 \ 追踪号与逻辑时钟溯源]),
    (3 * (bw + gap), [四、剖析底层机理], [*调试器原理与踪迹栈*],
      [系统调用附着与读写 \ 陷阱指令覆写与单步重装 \ 动态探针与可观测性]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([工具\ 落地], [场景\ 拓展], [深入\ 内核])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[最小反例沉淀为自动化用例])

  unit(draw, (0, 0.08), (W, 1.15),
    align(center)[*衔接 1.2.5 测试方法、1.2.6 模拟器与后续各章系统排错*\
      #small[排错提炼的最小可复现反例直接转化为回归测试，并支撑处理器仿真、操作系统内核与异构算子排错]],
    new: false, w: 0.85pt)
})
