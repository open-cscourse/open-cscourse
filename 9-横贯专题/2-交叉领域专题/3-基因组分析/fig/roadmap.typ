// 9.2.3 基因组分析开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 13.90 cm

  unit(draw, (0, 5.40), (W, 6.50),
    align(center)[*问题起点（承接 9.2.1 跨层剖析方法论与 5.2 访存带宽及计算复杂度规律）*\
      #small[对长约 32 亿碱基的四字母参考串做数十亿高噪声碎片近似匹配，在百吉字节数据流中重建个体基因组差异]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.40), (bw / 2, 4.74), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、数据生成与瓶颈定位], [*基因组测序与分析流程*],
      [四字母双螺旋与 30x 覆盖度碎片 \ 短读长低误码同长读长跨重复权衡 \ Phred 质量分数与 FASTQ 体积 \ 碱基识别与映射占总耗时六至八成]),
    (1 * (bw + gap), [二、索引过滤与动态规划], [*读段映射与序列比对*],
      [Minimizer 草图与 FM-Index 压缩 \ 鸽巢原理分段零假阴性预比对过滤 \ 筛除逾九成五假候选免除无效填表 \ Gotoh 仿射空位与带状动态规划]),
    (2 * (bw + gap), [三、统计推断与图结构演进], [*基因组分析专题*],
      [读段堆叠贝叶斯似然与深度变异检测 \ 单一线性参考偏见导致插入读段丢失 \ 泛基因组变异图拓扑比对与访存瓶颈 \ 德布鲁因图组装与宏基因组快速分类]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.48), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.88), (x + bw, 4.22),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([瓶颈\ 拆解], [下游\ 拓展])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.05), (x_to - 0.04, 3.05), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.55), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.88), (x_last, 1.26), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.57), anchor: "east", tiny[确立 9.2.4 跨层加速基线])

  unit(draw, (0, 0.08), (W, 1.22),
    align(center)[*下游硬件协同落点（直接衔接 9.2.4 基因组分析加速）*\
      #small[规则反斜线波前契合位并行与脉动阵列，百吉字节轻量过滤契合近存储卸载，纳米孔电流契合原始信号直配]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
