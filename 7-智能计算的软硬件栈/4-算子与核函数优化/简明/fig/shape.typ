// stage 0 解码单词元沿键值维并行切分合并（左）与分组查询头打包回矩阵乘（右）
// stage 1 无丢弃混合专家（Dropless MoE）的块对齐前缀和重排、持久化分组矩阵乘与加权合并
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 0.97cm, {
    import draw: *
    // 左半栏 Flash-Decoding 沿长键值维切分并行归并（0.0 到 6.55）
    rect((0.0, 0.2), (6.55, 4.85), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(96%))
    content((3.28, 4.58), text(size: 6.5pt, weight: "bold", fill: accent)[解码单词元（$N_q = 1$）沿键值维并行切分])

    unit(draw, (0.28, 3.35), (2.05, 4.18),
      align(center)[#small[单行查询 $q$]\ #tiny[$1 times d$ 难填满核]], bad: true, bg: white)

    for (k, y) in ((0, 3.65), (1, 2.75), (2, 1.85)) {
      let idx = k + 1
      unit(draw, (2.55, y), (4.55, y + 0.62),
        align(center)[#tiny[处理器 #idx 扫键值段 #idx]\ #tiny[得 $(m_#idx, ell_#idx, tilde(O)_#idx)$]],
        new: true, bg: white)
      line((2.05, 3.76), (2.55, y + 0.31), stroke: 0.75pt + accent, mark: arrow(accent))
    }

    unit(draw, (4.95, 2.15), (6.32, 3.95),
      align(center)[#small[在线归并]\ #tiny[同乘 $e^(m_k - m)$]\ #tiny[还原精确 $O$]], new: true, bg: white)

    for y in (3.96, 3.06, 2.16) {
      line((4.55, y), (4.95, 3.05), stroke: 0.75pt + accent, mark: arrow(accent))
    }

    unit(draw, (0.28, 0.45), (6.32, 1.48),
      align(center)[
        #small[上百个流式多处理器并行分担长上下文键值缓存]\
        #tiny[借指数重缩放公式归并，消除解码九成算力闲置]
      ], bg: white)

    // 右半栏 GQA 分组查询注意力头组打包（6.95 到 13.55）
    rect((6.95, 0.2), (13.55, 4.85), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(95%))
    content((10.25, 4.58), text(size: 6.5pt, weight: "bold", fill: accent)[分组查询注意力（GQA）头组打包回矩阵乘])

    unit(draw, (7.22, 2.45), (9.45, 4.18),
      align(center)[
        #small[$g = 8$ 个查询头]\
        #tiny[$q_1, q_2, dots, q_8$]\
        #tiny[共享同一组键值头]\
        #tiny[逐头单算退化为向量乘]
      ], bg: white)

    unit(draw, (10.05, 2.45), (13.28, 4.18),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[叠成紧凑查询块 $G times d$]]\
        #tiny[并入分块矩阵乘的行维 $M$]\
        #tiny[键值缓存只从片外读一遍]\
        #tiny[直接驱动张量核心矩阵指令]
      ], new: true, bg: white)

    line((9.45, 3.32), (10.05, 3.32), stroke: 1.0pt + accent, mark: arrow(accent))

    unit(draw, (7.22, 0.45), (13.28, 1.98),
      align(center)[
        #small[每搬入一次键值块被 $g = 8$ 个查询头共同消费]\
        #tiny[键值算术强度放大 8 倍，配微批次凑齐矩阵分块]
      ], bg: white, new: true)
  })
} else {
  canvas(length: 0.97cm, {
    import draw: *
    // 无丢弃混合专家（Dropless MoE）三步协同核函数链
    unit(draw, (0.0, 1.35), (3.15, 4.72),
      align(center)[
        #small[#text(fill: warn, weight: "bold")[动态路由不等长词元]]\
        #v(3pt)
        #tiny[发往专家 0 共 150 个词元]\
        #tiny[发往专家 1 共 28 个词元]\
        #tiny[发往专家 2 共 130 个词元]\
        #v(4pt)
        #tiny[散落无序且样本数悬殊]\
        #tiny[硬补齐最坏容量浪费算力]
      ], bad: true)

    unit(draw, (3.85, 1.35), (8.15, 4.72),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[1. 直方图统计与块对齐前缀和重排]]\
        #v(3pt)
        #tiny[按张量核心分块边长 $B_M = 64$ 向上取整]\
        #tiny[专家 0 占 3 块，专家 1 占 1 块，专家 2 占 3 块]\
        #tiny[构造连续对齐缓冲区，不丢弃任何词元]\
        #v(4pt)
        #tiny[仅各专家尾块含少量填充零]\
        #tiny[同步生成虚拟分块偏移表与反向索引表]
      ], new: true)

    unit(draw, (8.85, 1.35), (13.55, 4.72),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[2. 持久化分组矩阵乘与反向加权合并]]\
        #v(3pt)
        #tiny[单个常驻核函数驻留全部流式多处理器]\
        #tiny[按虚拟分块表连续认领各专家 $B_M times B_N$ 任务]\
        #tiny[全程零主机同步停顿，片上双缓冲满速运转]\
        #v(4pt)
        #tiny[算完按反向索引表将各专家输出乘门控权重]\
        #tiny[原位归约还原回原始词元顺序]
      ], new: true)

    line((3.15, 3.05), (3.85, 3.05), stroke: 1.05pt + accent, mark: arrow(accent))
    line((8.15, 3.05), (8.85, 3.05), stroke: 1.05pt + accent, mark: arrow(accent))

    rect((0.0, 0.18), (13.55, 0.98), radius: 0.1, stroke: 0.85pt + accent, fill: accent.lighten(95%))
    content((6.78, 0.58),
      small[把动态不规则的条件计算重新规整为连续对齐的紧凑分块，借以无缝复用高吞吐分块矩阵乘底座])
  })
}
