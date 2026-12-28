// 7.3.5 块与线程层中间表示与后端代码生成开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.3.1 多层方言与 7.3.4 循环调度）*\
      #small[调度后的标量循环仍无法直驱硬件矩阵单元、显式片上存储域与全栈算子库分派决策]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、指令与访存下降], [*张量化与片上域*],
      [内层小块匹配矩阵原语 \ 显式分配片上专用存储 \ 异步搬运与同步屏障]),
    (1 * (bw + gap), [二、多层方言下降], [*块与线程层优化遍*],
      [TTIR 到 TTGIR 下降 \ 连续对齐向量化推导 \ 加载前置与寄存器分配]),
    (2 * (bw + gap), [三、全栈混合后端], [*联合划分与库分派*],
      [算子集收编为核心原语 \ 前反向联合图最小割 \ 代码生成与厂商库择优]),
    (3 * (bw + gap), [四、确立分工边界], [*编译边界与核函数*],
      [逐元素与常规归约甜点 \ 在线重排与动态页瓶颈 \ 收束编译并交接 7.4]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([方言\ 下降], [全栈\ 集成], [边界\ 交接])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[瓶颈算子深入底层优化])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*收束 7.3 AI 编译器并衔接 7.4 算子与核函数优化*\
      #small[通用编译器自动消化海量逐元素与常规融合子图，核心性能瓶颈交由 7.4 专用核函数接力攻克]],
    new: false, w: 0.85pt)
})
