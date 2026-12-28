// 7.3.5 块与线程层中间表示逐层下降流水线与关键后端优化遍。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧：四层 IR 逐级下降链条（宽 5.80 cm，单行控制在 19 字以内）
  content((2.90, 5.52), anchor: "center", small[*多层中间表示下降管线*])

  unit(draw, (0, 4.22), (5.80, 5.24),
    [*高层块级方言（如 TTIR）*\ #v(1pt) #tiny[多维张量块为一等值，屏蔽硬件线程细节]],
    new: true, w: 0.9pt)

  line((2.90, 4.22), (2.90, 3.84), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0, 2.82), (5.80, 3.84),
    [*设备线程布局方言（如 TTGIR）*\ #v(1pt) #tiny[类型编码线程束布局，消去冗余布局转换]],
    new: true, w: 0.9pt)

  line((2.90, 2.82), (2.90, 2.44), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0, 1.42), (5.80, 2.44),
    [*通用底层表示（LLVM IR）*\ #v(1pt) #tiny[区分全局与共享地址空间、向量与内联原语]],
    bg: white, w: 0.85pt)

  line((2.90, 1.42), (2.90, 1.04), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0, 0.02), (5.80, 1.04),
    [*目标架构指令（PTX 或 AMDGCN）*\ #v(1pt) #tiny[完成物理寄存器分配、指令排布与机器码生成]],
    bg: grey.lighten(35%), w: 0.85pt)

  // 右侧：三项关键编译器分析与代码生成决策遍（宽 7.45 cm，单行控制在 24 字以内）
  content((10.275, 5.52), anchor: "center", small[*编译器关键分析与后端下降遍*])

  unit(draw, (6.55, 3.70), (14.00, 5.24),
    [*一、轴向连续性与对齐静态推导*\ #v(2pt)
      #tiny[沿数据流追踪指针基址对齐幂次与连续步长长度 \ 合法时将 8 个半精度元素合并为 128 位访存指令]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)

  unit(draw, (6.55, 1.86), (14.00, 3.40),
    [*二、定长循环展开与加载前置预取*\ #v(2pt)
      #tiny[将第 t+1 步异步加载提升至第 t 步矩阵计算之前 \ 借片上多缓冲环形槽位隐藏数百拍显存读取延迟]],
    bg: okc.lighten(92%), c: okc, w: 0.85pt)

  unit(draw, (6.55, 0.02), (14.00, 1.56),
    [*三、物理寄存器配额与占用率权衡*\ #v(2pt)
      #tiny[预取越深则单线程存活寄存器越多、驻留线程束越少 \ 后端须在指令级并行度与防止寄存器溢出之间折中]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  // 横向虚线关联箭头
  line((6.55, 4.47), (5.82, 4.03), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  line((6.55, 2.63), (5.82, 2.63), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))
  line((6.55, 0.79), (5.82, 1.23), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
})
