// 5.2.6 局部性与通信优化开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.02
  let gap = 0.90
  let W = 3 * bw + 2 * gap  // 13.86 cm

  unit(draw, (0, 5.15), (W, 6.14),
    align(center)[*问题起点（承接 3.3 存储层次一致性、5.2.3 屋顶线平衡点与 5.2.5 单核向量化）*\
      #small[消除跨存储层级的垂直无效访存与跨核心节点的水平通信争用，让数据供给跟上并行算术吞吐]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.15), (bw / 2, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、循环级局部性], [*缓存友好的代码*],
      [64 B 缓存行与跨步带宽坍塌 \ 循环交换消除大步长跨行跳跃 \ 循环融合省去中间数组往返 \ 缓存分块将算子推过平衡点]),
    (1 * (bw + gap), [二、结构与渐近下界], [*数据布局与缓存复杂度*],
      [AoS、SoA 与混合分块载荷 \ 字段对齐、内存池与 Z 曲线 \ 理想缓存模型与红蓝卵石下界 \ 缓存感知分块与缓存无关分治]),
    (2 * (bw + gap), [三、多核与跨节点], [*并行程序的通信与争用*],
      [MESI 伪共享乒乓与 64 B 对齐 \ 锁与原子争用及本地缓冲归约 \ 二维与 2.5D 划分降表面积比 \ 非阻塞双缓冲重叠计算与通信]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.26), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.76), (x + bw, 4.00),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([结构\ 深化], [水平\ 推广])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.06, 2.88), (x_to - 0.06, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.36), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.76), (x_last, 1.15), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.46), anchor: "east", tiny[支撑异构算子与分布式集群])

  unit(draw, (0, 0.08), (W, 1.12),
    align(center)[*衔接 7.4.1、7.4.2 加速器算子合并访存与分块核函数及 8.1.2、8.1.5 分布式训练通信*\
      #small[为张量内存布局设计、片上多级矩阵分块以及大规模集合通信与张量并行划分奠定算法与系统基础]],
    new: false, w: 0.85pt)
})
