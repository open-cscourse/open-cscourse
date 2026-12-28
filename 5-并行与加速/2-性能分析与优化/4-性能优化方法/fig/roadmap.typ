// 5.2.4 性能优化方法开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.26
  let gap = 0.61
  let W = 3 * bw + 2 * gap  // 14.00 cm

  unit(draw, (0, 5.15), (W, 6.15),
    align(center)[*问题起点（承接 5.2.1 性能定律、5.2.2 稳态剖析与 5.2.3 屋顶线模型）*\
      #small[具备定量定律与瓶颈观测手段后，仍需科学改造闭环与通用工程原则将诊断转化为可维护的高速软件]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.15), (bw / 2, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、科学方法论], [*五步闭环与停止边界*],
      [警惕过早微调非关键路径 \ 目标与正确性基线先行 \ 定律假设与单变量验证 \ 回归防护与收益停止准则]),
    (1 * (bw + gap), [二、跨层优化原则], [*四类资源维度改造法则*],
      [降阶剪枝减少总工作量 \ 强度削减与快慢路径分流 \ 预计算索引与工作集紧凑 \ 批处理分摊固定启动开销]),
    (2 * (bw + gap), [三、定量阶梯案例], [*距离矩阵逾十一万倍提速*],
      [数组批处理消解解释器开销 \ 代数恒等展开规约为矩阵乘 \ 二级缓存分块跨越平衡点 \ 多累加器与多核逼近平顶]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.26), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.78), (x + bw, 4.00),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([指导\ 策略], [串联\ 实战])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.89), (x_to - 0.04, 2.89), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.38), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.78), (x_last, 1.15), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.46), anchor: "east", tiny[下沉至指令与存储细节])

  unit(draw, (0, 0.10), (W, 1.12),
    align(center)[*衔接 5.2.5 单核代码优化与 5.2.6 局部性与通信优化*\
      #small[为编译器优化障碍解除、指令级并行循环展开、缓存友好数据布局转换与多核无争用同步确立总纲]],
    new: false, w: 0.85pt)
})
