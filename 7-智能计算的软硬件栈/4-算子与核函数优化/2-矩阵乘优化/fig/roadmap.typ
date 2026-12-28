// 7.4.2 矩阵乘优化开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.06
  let gap = 0.54
  let W = 4 * bw + 3 * gap  // 13.86 cm (含外边距严格小于 14.5 cm)

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*问题起点（承接 5.3.2、5.3.3、7.1.2 与 7.4.1）*\
      #small[朴素矩阵乘每次乘加重复读取片外显存，现代张量核心高算力屋顶迫使核函数兼具高数据重用与深度异步流水]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、算术强度与复用], [*复杂度与多级分块*],
      [朴素内积访存带宽墙 \ 二维外积与多级分块 \ 批量与分组矩阵乘形态]),
    (1 * (bw + gap), [二、片上存储协同], [*共享内存与寄存器*],
      [线程块协作合并取数 \ 异或重排消除体冲突 \ 二级缓存分组派发重排]),
    (2 * (bw + gap), [三、集群级异步流水], [*瘦长切分与集群流水*],
      [Split-K 与 Stream-K \ TMA 搬运与簇内多播 \ 生产者消费者线程束]),
    (3 * (bw + gap), [四、并发安全与精度], [*屏障同步与数值验证*],
      [满空屏障与奇偶相位 \ 命名屏障与代理栅栏 \ 状态机与混合精度核验]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([映射\ 层次], [异步\ 升级], [安全\ 收敛])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[奠定后续计算密集与复合算子基础])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.3 至 7.4.7 核心算子谱系*\
      #small[分块矩阵乘与异步屏障机制直接支撑 Im2Col 卷积归约、Triton 块级编译、分块注意力与混合专家核函数]],
    new: false, w: 0.85pt)
})
