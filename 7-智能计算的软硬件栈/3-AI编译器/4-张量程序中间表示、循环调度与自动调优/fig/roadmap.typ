// 7.3.4 张量程序中间表示、循环调度与自动调优开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.3.2 图改写与 7.3.3 图级算子融合）*\
      #small[同一融合子图在异构硬件上存在海量循环嵌套与分块顺序，执行延迟相差一至两个数量级]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、解耦算法与策略], [*张量程序与调度分离*],
      [计算定义与执行解耦 \ 张量表达式声明语义 \ TensorIR 块与调度树]),
    (1 * (bw + gap), [二、重组局部与并行], [*循环变换与调度原语*],
      [拆分重排与多级分块 \ 计算位置移动与内联 \ 并行向量化归约分解]),
    (2 * (bw + gap), [三、严守语义等价界], [*循环依赖与多面体*],
      [读写依赖与距离向量 \ 循环交换并行合法性 \ 多面体倾斜变换边界]),
    (3 * (bw + gap), [四、搜索候选调度空间], [*自动调优与自动调度*],
      [模板调优与代价模型 \ 退火搜索与真机实测 \ 无模板草图轨迹演化]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([原语\ 改写], [依赖\ 校验], [学习\ 寻优])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[输出合法高吞吐循环程序])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.3.5 块与线程层中间表示与后端代码生成*\
      #small[完成循环分块与自动调度后，继续向张量核心指令张量化、共享内存排布与底层机器码下降]],
    new: false, w: 0.85pt)
})
