// 7.3.1 算子与硬件 M×N 两两手工适配对比 M+N 共享多层中间表示漏斗架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm，左面板 [0, 6.80]，右面板 [7.30, 14.20]
  rect((0, 0), (6.80, 6.00), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.40, 5.65), anchor: "center", small(text(fill: warn)[*两两手工适配算子库路线（$M times N$ 条路径）*]))

  let left_fe = (
    (0.20, [PyTorch\ 算子集]),
    (1.85, [JAX\ 函数图]),
    (3.50, [TensorFlow\ 静态图]),
    (5.15, [新兴定制\ 融合算子]),
  )
  let left_hw = (
    (0.20, [图形处理器\ GPU]),
    (1.85, [张量处理器\ TPU]),
    (3.50, [达芬奇架构\ NPU]),
    (5.15, [端侧异构\ SoC]),
  )

  for (x, lbl) in left_fe {
    unit(draw, (x, 4.35), (x + 1.45, 5.22), tiny(lbl), bg: white, c: ink, w: 0.7pt)
  }
  for (x, lbl) in left_hw {
    unit(draw, (x, 1.18), (x + 1.45, 2.05), tiny(lbl), bg: white, c: ink, w: 0.7pt)
  }
  for (xf, _) in left_fe {
    for (xh, _) in left_hw {
      line((xf + 0.725, 4.35), (xh + 0.725, 2.05), stroke: 0.55pt + warn.lighten(25%), mark: arrow(warn.lighten(25%)))
    }
  }
  unit(draw, (0.20, 0.18), (6.60, 0.96),
    tiny(text(fill: warn)[每涌现一类新复合算子\ 均须在 $N$ 款硬件上手工补齐核函数库]),
    bg: warn.lighten(92%), c: warn, w: 0.7pt)

  // 右面板
  rect((7.30, 0), (14.20, 6.00), radius: 0.12, fill: accent.lighten(96%), stroke: 0.8pt + accent)
  content((10.75, 5.65), anchor: "center", small(text(fill: accent)[*共享多层中间表示编译路线（$M + N$ 漏斗）*]))

  let right_fe = (
    (7.50, [PyTorch\ 图捕获]),
    (9.15, [JAX\ 追踪图]),
    (10.80, [静态图与\ 交换格式]),
    (12.45, [高层领域\ 算子定义]),
  )
  let right_hw = (
    (7.50, [GPU 机器码\ 与张量核]),
    (9.15, [TPU 脉动阵\ 指令流]),
    (10.80, [NPU 矩阵与\ 搬运流水]),
    (12.45, [端侧向量与\ 专用指令]),
  )

  for (x, lbl) in right_fe {
    unit(draw, (x, 4.35), (x + 1.48, 5.22), tiny(lbl), bg: white, c: ink, w: 0.7pt)
    line((x + 0.74, 4.35), (10.75, 3.88), stroke: 0.7pt + accent, mark: arrow(accent))
  }

  unit(draw, (7.60, 2.52), (13.90, 3.88),
    align(center)[#small[*共享多层中间表示与优化管线*]\
      #v(2pt) #tiny[图级改写融合 $->$ 循环分块调度 $->$ 硬件指令映射]],
    new: true, w: 0.9pt)

  for (x, lbl) in right_hw {
    unit(draw, (x, 1.18), (x + 1.48, 2.05), tiny(lbl), bg: white, c: ink, w: 0.7pt)
    line((10.75, 2.52), (x + 0.74, 2.05), stroke: 0.7pt + accent, mark: arrow(accent))
  }

  unit(draw, (7.50, 0.18), (13.98, 0.96),
    tiny(text(fill: accent)[前端算子拆解与后端指令生成彻底解耦\ 新算子自动复用多层共享优化遍]),
    new: true, w: 0.7pt)
})
