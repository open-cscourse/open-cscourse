// 本小节的逻辑结构导图。展示从朴素实现暴露的三类代表性局限出发，
// 依次搭建数据表示、模型与训练组织、异构执行三层互补抽象，最终汇聚至主流框架与大模型软件栈。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 3.95
  let gap = 1.15
  let W = 3 * cw + 2 * gap  // 14.15 cm (< 15 cm)
  let x1 = 0
  let x2 = cw + gap
  let x3 = 2 * (cw + gap)

  // 起点：确立问题域
  unit(draw, (0, 6.25), (W, 7.25),
    align(center)[*朴素实现及其局限* \ #small[以无框架两层异或网络为基线，具象化至少三类代表性编程与扩展局限]],
    new: false)

  // 从起点分叉至三个互补抽象层面（明确体现分层互补而非单一线性递进）
  let ym = 5.95
  line((W / 2, 6.25), (W / 2, ym), stroke: 0.8pt + ink)
  line((x1 + cw / 2, ym), (x3 + cw / 2, ym), stroke: 0.8pt + ink)
  for xc in (x1 + cw / 2, x2 + cw / 2, x3 + cw / 2) {
    line((xc, ym), (xc, 5.55), stroke: 0.8pt + ink, mark: arrow(ink))
  }

  // 三列：上方为对应局限，下方为核心抽象块
  let cols = (
    (x1, [数据表示层（基础对象）], [维度硬编码，变换须复制],
      [*张量与视图抽象*],
      [步长与偏移分离视图与存储 \ 零拷贝转置、切片与广播 \ 权衡非连续代价与紧凑化]),
    (x2, [模型与训练层（向上组织）], [状态散落，结构与更新耦合],
      [*模块与优化器接口*],
      [模块封装参数、缓冲区与前向 \ 优化器解耦参数更新规则 \ 串联训练循环与外围设施]),
    (x3, [异构执行层（向下落地）], [绑定主机，难跨设备扩展],
      [*设备与算子分派*],
      [设备标识、执行流与内存池 \ 按设备与类型二级分派核函数 \ 适配树外硬件与自定义算子]),
  )

  for (x, tag, prob, title, detail) in cols {
    // 层级标签
    content((x + cw / 2, 5.38), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    // 局限框（淡红描边与底色，与 common.typ 的 warn 约定一致）
    unit(draw, (x, 4.45), (x + cw, 5.15),
      align(center)[#tiny(text(fill: warn)[#prob])],
      bg: warn.lighten(92%), c: warn, w: 0.75pt)
    // 局限 → 抽象
    line((x + cw / 2, 4.45), (x + cw / 2, 3.98), stroke: 0.8pt + accent, mark: arrow(accent))
    content((x + cw / 2 + 0.12, 4.22), anchor: "west", tiny(text(fill: accent)[应对]))
    // 抽象主框（蓝色 accent）
    unit(draw, (x, 2.05), (x + cw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(2pt) #tiny(detail)],
      new: true, w: 0.95pt)
  }

  // 横向依赖箭头，解释为何按“数据 → 模型 → 硬件”的顺序展开
  line((x1 + cw + 0.08, 3.0), (x2 - 0.08, 3.0),
    stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
  content((x1 + cw + gap / 2, 3.44), anchor: "center", align(center, tiny(text(fill: accent)[提供\ 数据对象])))

  line((x2 + cw + 0.08, 3.0), (x3 - 0.08, 3.0),
    stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
  content((x2 + cw + gap / 2, 3.44), anchor: "center", align(center, tiny(text(fill: accent)[跨设备\ 执行模型])))

  // 汇聚至底部全局视野
  let yb = 1.65
  for xc in (x1 + cw / 2, x2 + cw / 2, x3 + cw / 2) {
    line((xc, 2.05), (xc, yb), stroke: 0.8pt + ink)
  }
  line((x1 + cw / 2, yb), (x3 + cw / 2, yb), stroke: 0.8pt + ink)
  line((W / 2, yb), (W / 2, 1.25), stroke: 0.8pt + ink, mark: arrow(ink))
  content((W / 2 + 0.16, 1.44), anchor: "west", tiny[汇聚共同骨架，转向宏观格局])

  unit(draw, (0, 0.1), (W, 1.22),
    align(center)[*主流框架架构与大模型软件栈分工* \ #small[比较主流框架在计算图与编译边界上的分野，厘清框架作为张量编排层的定位，衔接 7.2.2 至 7.4]],
    bg: accent.lighten(93%), c: accent, w: 0.9pt)
})
