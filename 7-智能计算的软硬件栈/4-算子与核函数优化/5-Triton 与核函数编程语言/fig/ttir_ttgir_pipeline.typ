// Triton 从 TTIR 到 TTGIR 再到硬件指令的编译下降与布局流转流水线
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 阶段 1：TTIR
  rect((0, 0.3), (4.9, 6.3), radius: 0.16, fill: grey-f, stroke: 0.8pt + grey-s)
  content((2.45, 5.8), anchor: "center", text(weight: "bold")[1. 块级中间表示 TTIR])

  card(
    draw,
    (0.35, 3.55),
    (4.55, 5.25),
    [纯张量块运算语义 \ `tensor<128x64xf16>` \ 与硬件线程数完全解耦],
    fill: blue-f,
    stroke-c: blue-s,
  )
  card(
    draw,
    (0.35, 0.75),
    (4.55, 2.95),
    [编译期块级分析 \ 依 `constexpr` 展开循环 \ 识别连续步长与对齐],
    fill: white,
    stroke-c: grey-s,
  )
  line((2.45, 3.55), (2.45, 2.95), stroke: 0.8pt + grey-s, mark: arrow-mark(grey-s))

  // 阶段 2：TTGIR
  rect((5.7, 0.3), (11.5, 6.3), radius: 0.16, fill: grey-f, stroke: 0.8pt + blue-s)
  content((8.6, 5.8), anchor: "center", text(weight: "bold", fill: blue-s)[2. 设备布局表示 TTGIR])

  card(
    draw,
    (5.95, 4.15),
    (11.25, 5.25),
    [`#blocked` 合并加载全局显存],
    fill: blue-f,
    stroke-c: blue-s,
  )
  card(
    draw,
    (5.95, 2.45),
    (11.25, 3.55),
    [`#shared` 异或无冲突片上暂存],
    fill: green-f,
    stroke-c: green-s,
  )
  card(
    draw,
    (5.95, 0.75),
    (11.25, 1.85),
    [`#mma` 对齐矩阵寄存器片段],
    fill: orange-f,
    stroke-c: orange-s,
  )
  line((8.6, 4.15), (8.6, 3.55), stroke: 0.8pt + blue-s, mark: arrow-mark(blue-s))
  line((8.6, 2.45), (8.6, 1.85), stroke: 0.8pt + green-s, mark: arrow-mark(green-s))

  // 阶段 3：目标代码与缓存
  rect((12.3, 0.3), (17.2, 6.3), radius: 0.16, fill: grey-f, stroke: 0.8pt + green-s)
  content((14.75, 5.8), anchor: "center", text(weight: "bold", fill: green-s)[3. 目标指令与特化缓存])

  card(
    draw,
    (12.65, 3.55),
    (16.85, 5.25),
    [硬件原语生成 \ 128 位向量访存 \ 矩阵乘累加指令],
    fill: green-f,
    stroke-c: green-s,
  )
  card(
    draw,
    (12.65, 0.75),
    (16.85, 2.95),
    [即时编译缓存 \ 按类型对齐哈希 \ 微秒级直接发射],
    fill: white,
    stroke-c: green-s,
  )
  line((14.75, 3.55), (14.75, 2.95), stroke: 0.8pt + green-s, mark: arrow-mark(green-s))

  // 阶段间横向箭头
  line((4.9, 3.3), (5.7, 3.3), stroke: 1.0pt + blue-s, mark: arrow-mark(blue-s))
  line((11.5, 3.3), (12.3, 3.3), stroke: 1.0pt + green-s, mark: arrow-mark(green-s))
})
