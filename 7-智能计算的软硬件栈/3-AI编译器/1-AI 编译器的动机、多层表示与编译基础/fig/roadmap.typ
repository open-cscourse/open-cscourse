// 7.3.1 AI 编译器的动机、多层表示与编译基础开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.1 异构加速器与 7.2.3 计算图捕获）*\
      #small[多样化模型算子与多代异构硬件两两手工适配成本失控，框架捕获的计算图亟待跨层自动编译]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立编译动因], [*组合爆炸与范式差异*],
      [算子与硬件两两适配困境 \ 张量数据流对比标量控制流 \ 训练推理约束与三阶段演进]),
    (1 * (bw + gap), [二、建立分层骨架], [*多层表示与 MLIR 方言*],
      [单一中间表示的语义断层 \ 图级、循环级与硬件级下降 \ 方言共存与渐进式部分下降]),
    (2 * (bw + gap), [三、统一跨层视图], [*编译目标与双横轴*],
      [减依赖、释算力与通用优化 \ 同模块混编图、循环与外库 \ 等价强度与搜索决策双横轴]),
    (3 * (bw + gap), [四、审视部署路线], [*交换格式与动态演进*],
      [ONNX 开放计算图离线导出 \ 树式解析对比偏移表零拷贝 \ 大模型动态推理的路线转向]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([分层\ 解耦], [跨层\ 建模], [路线\ 对照])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[确立整节分层坐标])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*统领 7.3.2 至 7.3.5 逐层下降主线*\
      #small[沿双横轴依次展开图捕获与改写（7.3.2）、融合与内存规划（7.3.3）、循环调度（7.3.4）及块级代码生成（7.3.5）]],
    new: false, w: 0.85pt)
})
