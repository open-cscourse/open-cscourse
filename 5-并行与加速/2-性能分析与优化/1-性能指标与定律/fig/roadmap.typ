// 5.2.1 性能指标与定律开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.05
  let gap = 0.54
  let W = 4 * bw + 3 * gap  // 13.82 cm

  unit(draw, (0, 5.10), (W, 6.05),
    align(center)[*问题起点（承接 3.2.2 流水线吞吐、3.3.1 存储延迟与 5.1.1 并行加速比）*\
      #small[硬件部件的标称峰值与真实程序的实测耗时之间横亘着尾延迟、串行争用、排队拥塞与协议放大]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、度量与量级], [*性能指标与延迟阶梯*],
      [延迟分位数与吞吐口径 \ 三类均值与基准机悖论 \ 跨九个数量级延迟表]),
    (1 * (bw + gap), [二、并行扩展界], [*阿姆达尔与通用扩展*],
      [固定负载强扩展与异构 \ 放大负载古斯塔夫森律 \ 冈瑟通用扩展倒退峰值]),
    (2 * (bw + gap), [三、并发与排队], [*利特尔定律与尾延迟*],
      [稳态守恒与在途字节数 \ M/M/1 利用率非线性拐点 \ 金曼变异系数拥塞放大]),
    (3 * (bw + gap), [四、饱和与传输], [*系统瓶颈与有效带宽*],
      [瓶颈饱和并发度拐点 \ 启动开销与半带宽长度 \ 缓存行粒度与协议放大]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.24), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.98),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([并行\ 上界], [稳态\ 排队], [资源\ 封顶])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.89), (x_to - 0.03, 2.89), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.36), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[确立剖析与核算标尺])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 5.2.2 测量与剖析、5.2.3 Roofline 模型与 5.3.2 加速器访存优化*\
      #small[为硬件计数器采样定位瓶颈、计算强度屋顶线边界核算以及高带宽显存在途并发度设计提供定量依据]],
    new: false, w: 0.85pt)
})
