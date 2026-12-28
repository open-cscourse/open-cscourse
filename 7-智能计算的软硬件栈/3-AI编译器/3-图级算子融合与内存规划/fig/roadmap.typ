// 7.3.3 图级算子融合与内存规划开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.30
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 14.20 cm

  unit(draw, (0, 5.10), (W, 6.08),
    align(center)[*问题起点（承接 7.3.2 等价改写后的整洁计算图）*\
      #small[逐算子独立发射核函数引发片外高带宽显存反复读写与启动延迟，跨子图落地的中间张量又极易撑爆显存容量]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.45), stroke: 0.85pt + ink, mark: arrow(ink))
  content((bw / 2 + 0.15, 4.78), anchor: "west", tiny[消除冗余片外落地])

  let cols = (
    (0 * (bw + gap), [一、削减片外往返], [*访存动因与基本融合模式*],
      [逐算子显存流量与微秒启动开销 \ 纵向流水融合与横向并行融合 \ 推理期批归一化参数代数折叠 \ 矩阵乘累加器写回尾声融合]),
    (1 * (bw + gap), [二、界定合法子图], [*循环判据、支配树与图算协同*],
      [单射、归约与密集核心循环分类 \ 后支配树汇合检查防有向环死锁 \ 寄存器溢出与重复计算退化反例 \ 图算融合与低比特即时反量化]),
    (2 * (bw + gap), [三、压缩峰值容量], [*生命周期分析与静态显存复用*],
      [静态常驻参数与瞬态激活内存划分 \ 拓扑序下活跃闭区间与原地覆盖 \ 按体积降序二维时间地址偏移装箱 \ 编译期静态规划与运行时内存池]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.22), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.75), (x + bw, 3.98),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([合法性\ 边界], [跨子图\ 落地])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.86), (x_to - 0.04, 2.86), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.32), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.75), (x_last, 1.15), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.45), anchor: "east", tiny[每个融合子图绑定固定显存偏移])

  unit(draw, (0, 0.08), (W, 1.12),
    align(center)[*衔接 7.3.4 张量程序中间表示、循环调度与自动调优*\
      #small[完成图级算子融合与全局工作区偏移分配后，编译器进入单个融合子图内部生成显式多重循环并实施分块调优]],
    new: false, w: 0.85pt)
})
