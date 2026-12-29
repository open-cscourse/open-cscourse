// 7.4.8 昇腾芯片 AI Core 与 AI CPU 分工及核内并行指令队列微架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧昇腾片上异构分工 (x: 0 .. 6.0)
  rect((0, 0.0), (6.0, 6.4), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((3.0, 5.95), anchor: "center", text(fill: ink, weight: "medium")[昇腾片上异构算子分工])

  box_node(draw, (0.40, 3.40), (5.60, 5.40),
    [
      #text(fill: c_blue, weight: "medium")[AI Core 张量核心阵列] \
      #small[Ascend C 核函数主力执行 \ 承担稠密矩阵与向量运算]
    ],
    tone: "blue")

  box_node(draw, (0.40, 0.50), (5.60, 2.50),
    [
      #text(fill: c_grey, weight: "medium")[片上 AI CPU 标量核心] \
      #small[设备侧就近处理动态分支 \ 与不规则索引，免除主机往返]
    ],
    tone: "grey", bg: white)

  line((5.60, 4.40), (6.65, 4.40), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  // 右侧单个 AI Core 核内多引擎异步队列 (x: 6.7 .. 18.0)
  rect((6.7, 0.0), (18.0, 6.4), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((12.35, 5.95), anchor: "center", text(fill: ink, weight: "medium")[单个 AI Core 核内并行指令队列])

  box_node(draw, (7.15, 0.85), (10.95, 5.25),
    [
      #text(fill: c_orange, weight: "medium")[Scalar 标量单元] \
      #small[顺序取指与循环寻址 \ 向各引擎异步派发指令]
    ],
    tone: "orange")

  box_node(draw, (12.05, 4.00), (17.55, 5.30),
    [
      #text(fill: c_orange, weight: "medium")[Cube 矩阵队列] \
      #small[单拍 $16^3$ 半精度乘加]
    ],
    tone: "orange", bg: white)

  box_node(draw, (12.05, 2.35), (17.55, 3.65),
    [
      #text(fill: c_green, weight: "medium")[Vector 向量队列] \
      #small[宽 SIMD 激活与归约]
    ],
    tone: "green")

  box_node(draw, (12.05, 0.70), (17.55, 2.00),
    [
      #text(fill: c_blue, weight: "medium")[MTE 搬运转换队列] \
      #small[异步 DMA 与随路格式重排]
    ],
    tone: "blue")

  line((10.95, 4.55), (12.02, 4.65), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
  line((10.95, 3.00), (12.02, 3.00), stroke: 0.85pt + c_green, mark: arrow(c_green))
  line((10.95, 1.45), (12.02, 1.35), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
})
