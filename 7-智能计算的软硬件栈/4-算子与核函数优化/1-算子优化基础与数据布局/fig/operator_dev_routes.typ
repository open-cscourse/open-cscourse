// 7.4.1 算子开发的三条工程路线与剖析选型阶梯
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧输入与剖析准入框
  box_node(draw, (0, 1.35), (4.3, 5.25),
    [性能剖析定热点\ \ 算屋顶线余量\ 按需逐级下沉],
    tone: "grey")

  line((4.3, 4.45), (5.2, 5.35), stroke: 1.0pt + c_green, mark: arrow(c_green))
  line((4.3, 3.30), (5.2, 3.30), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((4.3, 2.15), (5.2, 1.25), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  // 第一级：成熟算子库
  box_node(draw, (5.2, 4.58), (17.2, 6.18),
    [调用成熟算子库（cuBLAS / cuDNN / CUTLASS / CANN）\
     #small[标准矩阵乘与常规卷积可达屋顶上限 85% 至 95%]],
    tone: "green")

  line((11.2, 4.58), (11.2, 4.08), stroke: 0.9pt + c_grey, mark: arrow(c_grey))
  content((11.45, 4.33), anchor: "west", tiny[细粒度子图产生显存往返])

  // 第二级：AI 编译器自动融合
  box_node(draw, (5.2, 2.50), (17.2, 4.08),
    [AI 编译器自动融合（TorchInductor / TVM / OpenXLA）\
     #small[自动合并逐点运算与规整归约，省去中间落盘]],
    tone: "blue")

  line((11.2, 2.50), (11.2, 2.00), stroke: 0.9pt + c_grey, mark: arrow(c_grey))
  content((11.45, 2.25), anchor: "west", tiny[余量显著且需代数重排或动态路由])

  // 第三级：手写定制核函数
  box_node(draw, (5.2, 0.42), (17.2, 2.00),
    [手写定制核函数（Triton 块级原型至 CUDA / Ascend C）\
     #small[攻克在线注意力、寄存器反量化与混合专家派发]],
    tone: "orange")
})
