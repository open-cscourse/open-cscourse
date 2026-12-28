// 7.3.1 MLIR 统一操作结构、多方言共存与渐进式部分下降架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm，左面板 [0, 5.15] 展示统一 Op 递归结构，右面板 [5.55, 14.20] 展示方言渐进下降
  rect((0, 0), (5.15, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(30%))
  content((2.575, 6.14), anchor: "center", small[*统一操作（Operation）结构*])

  unit(draw, (0.22, 0.96), (4.93, 5.76), [], bg: white, c: accent, w: 0.9pt)
  content((2.575, 5.44), anchor: "center", tiny(text(fill: accent)[*外层操作（如 `scf.for` 循环）*]))

  unit(draw, (0.42, 4.46), (2.45, 5.12), tiny[SSA 操作数\ `Operands`], new: true, w: 0.7pt)
  unit(draw, (2.70, 4.46), (4.73, 5.12), tiny[编译期属性\ `Attributes`], new: true, w: 0.7pt)

  rect((0.42, 1.94), (4.73, 4.22), radius: 0.08, fill: accent.lighten(95%), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  content((2.575, 3.94), anchor: "center", tiny(text(fill: accent)[*嵌套区域 `Region` 与基本块*]))
  unit(draw, (0.60, 2.98), (4.55, 3.60), tiny[子操作一（如 `linalg.matmul`）], bg: white, c: ink, w: 0.65pt)
  unit(draw, (0.60, 2.16), (4.55, 2.78), tiny[子操作二（如 `arith.maxnumf`）], bg: white, c: ink, w: 0.65pt)

  unit(draw, (0.42, 1.14), (4.73, 1.72), tiny[SSA 输出结果 `Results`], new: true, w: 0.7pt)
  content((2.575, 0.48), anchor: "center", tiny[图节点、结构化循环与指令\ 共享同一套递归数据结构])

  // 右侧：多方言渐进式下降
  rect((5.55, 0), (14.20, 6.50), radius: 0.12, fill: accent.lighten(96%), stroke: 0.8pt + accent)
  content((9.875, 6.18), anchor: "center", small(text(fill: accent)[*多方言共存与渐进式部分下降流水线*]))

  unit(draw, (5.82, 4.92), (13.93, 5.88),
    align(center)[#tiny[*高层张量图方言（StableHLO / TOSA Dialect）*]\
      #tiny[不可变张量值语义，执行代数化简、常量折叠与子图改写]],
    bg: white, c: ink, w: 0.8pt)

  line((9.875, 4.92), (9.875, 4.48), stroke: 0.8pt + accent, mark: arrow(accent))
  content((10.05, 4.70), anchor: "west", tiny(text(fill: accent)[算子规整化与融合切分]))

  unit(draw, (5.82, 3.52), (13.93, 4.48),
    align(center)[#tiny[*结构化代数与缓冲方言（Linalg 与 Tensor / MemRef）*]\
      #tiny[显式暴露迭代轴与读写映射，完成分块融合并缓冲化为内存引用]],
    new: true, w: 0.85pt)

  line((7.82, 3.52), (7.82, 3.06), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.95, 3.52), (11.95, 3.06), stroke: 0.8pt + ink, mark: arrow(ink))
  content((9.88, 3.29), anchor: "center", tiny(text(fill: accent)[同模块多方言并存分流]))

  unit(draw, (5.82, 1.84), (9.82, 3.06),
    align(center)[#tiny[*循环与加速器方言*]\
      #tiny[`Affine` / `SCF` 循环方言\ `GPU` / `NVGPU` 矩阵指令]],
    new: true, w: 0.8pt)

  unit(draw, (10.08, 1.84), (13.93, 3.06),
    align(center)[#tiny[*外部库调用方言*]\
      #tiny[`Func` 运行时分派调用\ 对接厂商成熟算子库]],
    bg: white, c: ink, w: 0.8pt)

  line((7.82, 1.84), (8.80, 1.32), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.95, 1.84), (11.00, 1.32), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (5.82, 0.24), (13.93, 1.32),
    align(center)[#tiny[*底层指令集方言（LLVM / NVVM / ROCDL Dialect）*]\
      #tiny[生成主机机器码、设备核函数二进制（PTX / cubin）与调度入口]],
    bg: white, c: ink, w: 0.8pt)
})
