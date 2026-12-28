// 7.4.5 Triton 与核函数编程语言开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 5.3.2、7.1.2 与 7.3.5）*\
      #small[手写线程级核函数逼近硬件极限但开发移植成本高昂，高层框架逐算子下发又受困于频繁显存往返]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、提升编程粒度], [*块级执行与编译下降*],
      [单程序多数据块与掩码 \ 编译期常量与块内归约 \ TTIR 到 TTGIR 布局映射]),
    (1 * (bw + gap), [二、调优排错与移植], [*调优排错与跨平台*],
      [分块尺寸与多级软件流水 \ 编译缓存与启动开销控制 \ 分层排错与异构芯片移植]),
    (2 * (bw + gap), [三、提炼通用抽象], [*块语言生态与元编程*],
      [作用域、组合布局与屏障 \ 编译期元编程与扩展原语 \ Triton 与 TileLang 对比]),
    (3 * (bw + gap), [四、迈向自动开发], [*智能体与大模型生成*],
      [长尾算子测评反馈闭环 \ 独占评测隔离与反作弊 \ 自动拆解入库与公开基准]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([参数\ 寻优], [抽象\ 演进], [闭环\ 生成])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑大模型复合算子实现])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.6 至 7.4.8 复合算子与工业算子库*\
      #small[块级编程与自动调优直接支撑分块注意力（FlashAttention）、稀疏专家核函数以及跨厂商算子库交付]],
    new: false, w: 0.85pt)
})
