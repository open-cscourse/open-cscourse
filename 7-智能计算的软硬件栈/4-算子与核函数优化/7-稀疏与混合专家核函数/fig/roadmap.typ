// 7.4.7 稀疏与混合专家核函数开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.20
  let gap = 0.68
  let W = 3 * cw + 2 * gap  // 13.96 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*核心挑战（承接 7.4.2 稠密矩阵乘、7.4.3 稠密卷积与 7.4.4 持久化网格）*\
      #small[稀疏剪枝、三维点云与混合专家路由解耦参数容量与单步算力，却带来间接寻址、负载偏斜与张量核心闲置]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((cw / 2, 5.05), (cw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))
  line((cw + gap + cw / 2, 5.05), (cw + gap + cw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))
  line((2 * (cw + gap) + cw / 2, 5.05), (2 * (cw + gap) + cw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (cw + gap), [一、权重与图结构稀疏], [*稀疏格式与硬件二比四*],
      [对比 COO、CSR 与 BSR 开销\ 按非零元均分消除幂律拖尾\ 硬件二比四多路选择双倍算力]),
    (1 * (cw + gap), [二、三维几何空间稀疏], [*子流形稀疏卷积规则表*],
      [低占用点云避开立方级空算\ 空间哈希表构造偏移配对表\ 解耦为收集、紧凑乘与散射]),
    (2 * (cw + gap), [三、动态条件路由稀疏], [*无丢弃混合专家核函数*],
      [直方图前缀和分块对齐派发\ 持久化分组矩阵乘零同步执行\ 按反向索引表加权归约还原]),
  )

  for (x, tag, title, detail) in cols {
    content((x + cw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + cw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(4pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([矩阵\ 归约], [动态\ 扩展])
  for i in range(2) {
    let x_from = (i + 1) * cw + i * gap
    let x_to = (i + 1) * (cw + gap)
    line((x_from + 0.04, 2.75), (x_to - 0.04, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.18), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_mid = cw + gap + cw / 2
  line((x_mid, 1.80), (x_mid, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_mid + 0.15, 1.49), anchor: "west", tiny[共性思路在于把不规则稀疏重组为硬件擅长的紧凑分块矩阵乘])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.8 工业算子库交付与 8.1.5、8.2.4 专家并行系统*\
      #small[单卡稀疏与分组矩阵乘核函数向下封装入高性能算子库，向上与跨节点全对全集合通信融合为专家并行流水]],
    new: false, w: 0.85pt)
})
