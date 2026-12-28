// 多层中间表示漏斗与三层渐进下降骨架。左侧对比两两手写适配同共享核心原语漏斗及动态捕获守卫，
// 右侧展示图级、张量程序级、块与线程硬件级三层中间表示的逐级落地职责。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧上半对比 M×N 两两适配与 M+N 共享漏斗
  unit(draw, (0.0, 2.55), (2.48, 5.25), align(center)[
    #text(weight: "bold", fill: warn)[两两手写适配]\
    #tiny[4 套前端各 120 算子]\
    #tiny[直连 6 款异构芯片]\
    #tiny[维护 2880 套核函数]\
    #tiny[新组合逐个落回显存]
  ], bad: true)

  unit(draw, (2.68, 2.55), (5.25, 5.25), align(center)[
    #text(weight: "bold", fill: accent)[共享原语漏斗]\
    #tiny[收编为 32 个核心原语]\
    #tiny[前端 480 加后端 192]\
    #tiny[收敛至 672 项映射]\
    #tiny[优化遍由全生态共用]
  ], new: true)

  // 左侧下半绘制动态图捕获与符号形状守卫（宽 5.25 cm，每行不超过 22 字）
  unit(draw, (0.0, 0.08), (5.25, 2.22), align(center)[
    #text(weight: "bold")[字节码分段捕获与符号形状守卫]\
    #tiny[模拟字节码提取张量子图，遇障就地图断裂续接]\
    #tiny[可变维设为符号变量并加不等式守卫 s0 ≥ 2]\
    #tiny[将变长序列的重编译风暴压回常数级一两次]
  ], bg: luma(246))

  line((2.62, 2.22), (2.62, 2.55), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.25, 4.25), (5.72, 4.25), stroke: 1.0pt + accent, mark: arrow(accent))

  // 右侧外框绘制三层渐进下降与多方言同模块并存（宽 7.63 cm，总宽 13.35 cm）
  rect((5.72, 0.0), (13.35, 5.35), radius: 0.13, stroke: 0.9pt + accent, fill: accent.lighten(96%))
  content((9.53, 5.08), text(size: 6.5pt, weight: "bold", fill: accent)[
    三层中间表示渐进下降（多方言同模块并存与按需分流）
  ])

  unit(draw, (5.96, 3.65), (13.11, 4.78), align(center)[
    #text(weight: "bold", fill: accent)[第一层  图级中间表示（纯函数式数据流图）]\
    #small[代数化简、纵向与横向算子融合、按生命周期静态显存装箱]
  ], new: true, bg: white)

  line((9.53, 3.65), (9.53, 3.24), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.7, 3.44), anchor: "west", tiny[划定无环融合子图与工作区偏移])

  unit(draw, (5.96, 1.98), (13.11, 3.24), align(center)[
    #text(weight: "bold", fill: accent)[第二层  张量程序级中间表示（显式多重循环）]\
    #small[计算与调度分离，分块重排、多面体依赖校验与自动搜索调优]
  ], new: true, bg: white)

  line((9.53, 1.98), (9.53, 1.56), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.7, 1.77), anchor: "west", tiny[固定微块尺寸、片上作用域与分派])

  unit(draw, (5.96, 0.2), (13.11, 1.56), align(center)[
    #text(weight: "bold", fill: accent)[第三层  块与线程硬件级中间表示（布局与指令）]\
    #small[微块张量化为矩阵原语，推导宽向量对齐，织入异步搬运流水]
  ], new: true, bg: white)
})
