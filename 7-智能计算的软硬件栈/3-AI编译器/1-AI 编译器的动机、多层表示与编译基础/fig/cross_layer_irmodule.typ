// 7.3.1 跨层容器 IRModule 同模块混合演化与目标传递风格显存编排
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.2, 6.9), radius: 0.18, fill: grey_f, stroke: 0.95pt + blue_s)
  content((8.6, 6.4), anchor: "center", text(fill: blue_s, weight: "bold")[跨层编译模块 `IRModule` 同容器协同演化])

  box_node(draw, (1.8, 4.55), (15.4, 5.95),
    small(text(fill: blue_s)[*计算图入口调度函数 `@main`*\ 统一规划显存池，按目标传递风格（DPS）传入预分配输出缓冲区]),
    fill_c: blue_f, stroke_c: blue_s)

  line((5.6, 4.55), (4.4, 3.85), stroke: 0.9pt + grey_s, mark: arrow(grey_s))
  line((11.6, 4.55), (12.8, 3.85), stroke: 0.9pt + green_s, mark: arrow(green_s))

  box_node(draw, (0.8, 2.15), (8.0, 3.85),
    small[*外部厂商算子库符号*\ `call_extern("vendor_gemm")`\ 复用手写矩阵乘高性能核],
    fill_c: white, stroke_c: grey_s)

  box_node(draw, (9.2, 2.15), (16.4, 3.85),
    small(text(fill: green_s)[*同模块张量循环程序*\ `call_tir("fused_bias_relu")`\ 显式双重循环单次融合写出]),
    fill_c: green_f, stroke_c: green_s)

  line((4.4, 2.15), (5.8, 1.55), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((12.8, 2.15), (11.4, 1.55), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  box_node(draw, (1.8, 0.35), (15.4, 1.55),
    small(text(fill: orange_s)[*片外 HBM 缓冲区写回由 3 次降至 2 次*（省去偏置加法中间矩阵落地）]),
    fill_c: orange_f, stroke_c: orange_s)
})
