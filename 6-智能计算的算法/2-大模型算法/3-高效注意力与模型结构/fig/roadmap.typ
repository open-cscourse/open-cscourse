// 6.2.3 高效注意力与模型结构开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*问题起点（承接 6.2.1 标准稠密架构与 6.2.2 缩放定律）*\
      #small[标准注意力受困于 $O(N^2 d)$ 预填充算力与解码键值缓存带宽墙，稠密前馈层又将总参数容量与单词元算力刚性绑定]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、压缩键值缓存], [*键值共享与潜注意力*],
      [预填充与解码双瓶颈 \ 多查询与分组头共享 \ 低秩压缩与解耦位置]),
    (1 * (bw + gap), [二、突破二次序列], [*稀疏与核化线性注意力*],
      [局部窗口与全局汇聚 \ 原生块级动态稀疏化 \ 核特征映射结合改写]),
    (2 * (bw + gap), [三、演化状态记忆], [*状态空间与混合骨干*],
      [门控增量擦写关联态 \ 选择性状态并行扫描 \ 线性与全注意力交错]),
    (3 * (bw + gap), [四、解耦参数算力], [*混合专家与协同设计*],
      [细粒度加常驻共享层 \ 无损动态偏置控均衡 \ 多词元预测硬件对齐]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([降低\ 算力], [强化\ 召回], [扩展\ 容量])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[软硬件协同落地])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接第 7 章高性能融合核函数与第 8 章分布式训练推理系统*\
      #small[高效注意力与稀疏专家结构直接对接 7.4.6 FlashAttention 分块核函数、第 8 章专家并行通信与分页键值缓存服务]],
    new: false, w: 0.85pt)
})
