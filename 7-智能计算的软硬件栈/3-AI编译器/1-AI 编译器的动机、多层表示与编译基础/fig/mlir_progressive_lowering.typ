// 7.3.1 MLIR 多方言同模块并存与渐进式部分下降流水线
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (1.6, 6.4), (15.2, 7.8),
    small[*高层张量图方言（StableHLO / TOSA）*\ `tosa.matmul` $->$ `tosa.add` $->$ `tosa.relu`],
    fill_c: grey_f, stroke_c: grey_s)

  line((8.4, 6.4), (8.4, 5.8), stroke: 0.9pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (1.6, 4.4), (15.2, 5.8),
    small(text(fill: blue_s)[*结构化代数与缓冲化（Linalg / MemRef）*\ `linalg.matmul` $->$ `linalg.generic_bias_relu`]),
    fill_c: blue_f, stroke_c: blue_s)

  line((5.6, 4.4), (4.6, 3.8), stroke: 0.85pt + grey_s, mark: arrow(grey_s))
  line((11.2, 4.4), (12.2, 3.8), stroke: 0.85pt + green_s, mark: arrow(green_s))

  // 同模块多方言并存框
  rect((0.6, 2.0), (16.2, 3.8), radius: 0.16, fill: white, stroke: (paint: blue_s, thickness: 0.9pt, dash: "dashed"))
  content((8.4, 3.45), anchor: "center", small(text(fill: blue_s, weight: "bold")[同一模块内多方言合法并存与按需分流]))

  box_node(draw, (1.1, 2.2), (8.0, 3.15),
    small[外部库方言 `func.call_extern_gemm`],
    fill_c: grey_f, stroke_c: grey_s)

  box_node(draw, (8.8, 2.2), (15.7, 3.15),
    small(text(fill: green_s)[循环方言 `scf.for_bias_relu`]),
    fill_c: green_f, stroke_c: green_s)

  line((4.55, 2.0), (5.8, 1.45), stroke: 0.85pt + grey_s, mark: arrow(grey_s))
  line((12.25, 2.0), (11.0, 1.45), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  box_node(draw, (1.6, 0.15), (15.2, 1.45),
    small(text(fill: orange_s)[*底层指令集方言（LLVM / NVVM）*\ `func.call_extern_gemm` 与 `llvm.loop_bias_relu` 并存链接]),
    fill_c: orange_f, stroke_c: orange_s)
})
