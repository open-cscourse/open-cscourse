// 5.2.3 Roofline 模型与负载核算开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 2.98
  let gap = 0.66
  let W = 4 * bw + 3 * gap  // 13.90 cm

  unit(draw, (0, 5.15), (W, 6.12),
    align(center)[*问题起点（承接 5.2.1 有效带宽定律与 5.2.2 硬件性能计数器剖析）*\
      #small[将程序的运算与访存需求同机器的多层算力与带宽供给放入统一坐标系，定位瓶颈并核算端到端训练与推理代价]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.15), (bw / 2, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、基础边界], [*计算强度与屋顶线*],
      [工作量与访存字节定义 \ 双对数斜顶与平衡点 \ 双平台算子瓶颈落点]),
    (1 * (bw + gap), [二、多维扩展], [*分层屋顶与平衡设计*],
      [算力与带宽多层天花板 \ 多级缓存与通信屋顶线 \ 平衡法则与分块下界]),
    (2 * (bw + gap), [三、模型负载], [*参数、运算与访存量*],
      [稠密解码器与训练法则 \ 混合精度状态与重计算 \ 推理预填充与解码缓存]),
    (3 * (bw + gap), [四、集群闭环], [*算力利用率与总成本*],
      [模型与硬件算力利用率 \ 重计算虚高与吞吐辨析 \ 卡时、电能与资金成本]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.26), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.82), (x + bw, 4.00),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([层次\ 细化], [算子\ 映射], [成本\ 折算])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.91), (x_to - 0.04, 2.91), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.38), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.82), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.50), anchor: "east", tiny[指导代码优化与集群规划])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 5.2.4 至 5.2.6 代码与局部性优化、7.4 算子分块核函数与 8.1、8.2 训推系统*\
      #small[为单核循环展开、缓存分块尺寸选取、融合注意力算子设计以及千卡集群容量与预算评估提供定量标尺]],
    new: false, w: 0.85pt)
})
