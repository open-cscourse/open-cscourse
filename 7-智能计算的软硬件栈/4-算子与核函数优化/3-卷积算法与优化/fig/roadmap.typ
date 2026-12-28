// 7.4.3 卷积算法与优化开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.4.1 数据布局与 7.4.2 矩阵乘优化）*\
      #small[二维滑动窗口相邻感受野高度重叠，朴素七重循环访存不连续且难以直接驱动硬件矩阵计算单元满载运行]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立数学模型], [*数学定义与朴素瓶颈*],
      [多通道互相关与尺寸推导 \ 权重共享与托普利茨表示 \ 七重循环局部性对齐缺陷]),
    (1 * (bw + gap), [二、归约矩阵算力], [*Im2Col 与隐式 GEMM*],
      [图像块展开复用矩阵单元 \ 全局显存膨胀与带宽代价 \ 片上坐标换算与分离卷积]),
    (2 * (bw + gap), [三、削减算术乘法], [*Winograd 快速卷积*],
      [一维最小滤波多项式推导 \ 二维克罗内克积降乘运算 \ 病态放大边界与分块布局]),
    (3 * (bw + gap), [四、适配端侧内存], [*端侧微内核与间接卷积*],
      [寄存器定制直接卷积内核 \ 指针间接表零拷贝寻址法 \ 低比特零点抵消量化内核]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([矩阵\ 归约], [变换\ 降乘], [零拷\ 定制])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑多路径动态分派算子库])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.4 至 7.4.8 异构算子生态与算子库架构*\
      #small[隐式矩阵归约、变换域加速与零拷贝微内核按核尺寸和硬件片上容量互补共存，构成工业算子库分派底座]],
    new: false, w: 0.85pt)
})
