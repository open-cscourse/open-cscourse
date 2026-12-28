// 7.3.4 计算与调度分离架构及 TensorIR 块结构示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 声明式计算定义
  unit(draw, (0, 0.15), (3.85, 5.75), [], bg: grey.lighten(45%), c: ink, w: 0.75pt)
  content((1.925, 5.42), anchor: "center", [*一、声明式计算定义*])
  content((1.925, 5.04), anchor: "center", tiny(text(fill: accent)[只声明算什么（数学语义）]))

  unit(draw, (0.22, 2.85), (3.63, 4.68),
    align(center)[*张量表达式（TE）*\ #v(2pt)
      #tiny[$C[i, j] = sum_k A[i, k] B[k, j]$ \ $Y[i, j] = max(0, C[i, j] + D[j])$]],
    new: false, w: 0.8pt)

  unit(draw, (0.22, 0.45), (3.63, 2.45),
    align(center)[*语义纯粹性约束*\ #v(2pt)
      #tiny[显式区分空间轴与归约轴 \ 无副作用且不含循环次序 \ 同一定义复用于多类芯片]],
    bg: white, c: accent, w: 0.75pt)

  line((3.88, 2.95), (4.42, 2.95), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.15, 3.38), anchor: "center", align(center, tiny[自动\ 下降]))

  // 中栏 TensorIR
  unit(draw, (4.45, 0.15), (9.55, 5.75), [], bg: accent.lighten(93%), c: accent, w: 0.85pt)
  content((7.00, 5.42), anchor: "center", text(fill: accent)[*二、张量程序 IR（TensorIR）*])
  content((7.00, 5.04), anchor: "center", tiny[显式循环嵌套与时空隔离块契约])

  unit(draw, (4.68, 2.75), (9.32, 4.68),
    align(center)[*循环嵌套与 `Block "matmul"`*\ #v(2pt)
      #tiny[外层循环 `for i, j, k` 携带调度注解 \ 块迭代元 `vi, vj`（空间）与 `vk`（归约） \ 显式契约 `reads(A, B)` 与 `writes(C)`]],
    bg: white, c: accent, w: 0.8pt)

  line((7.00, 2.75), (7.00, 2.38), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (4.68, 0.45), (9.32, 2.35),
    align(center)[*下游消费块 `Block "bias_relu"`*\ #v(2pt)
      #tiny[块迭代元 `vi, vj`（纯空间逐元素轴） \ 显式契约 `reads(C, D)` 与 `writes(Y)` \ 每次变换增量校验读写域合法性]],
    bg: white, c: ink, w: 0.75pt)

  line((9.58, 2.95), (10.12, 2.95), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.85, 3.38), anchor: "center", align(center, tiny[原语\ 改写]))

  // 右栏 调度策略与多目标派生
  unit(draw, (10.15, 0.15), (W, 5.75), [], bg: grey.lighten(45%), c: ink, w: 0.75pt)
  content((12.175, 5.42), anchor: "center", [*三、调度树与硬件派生*])
  content((12.175, 5.04), anchor: "center", tiny(text(fill: accent)[决定怎么算（不改数学公式）]))

  unit(draw, (10.37, 3.32), (13.98, 4.68),
    align(center)[*正交调度原语链*\ #v(2pt)
      #tiny[`split`、`reorder`、`fuse` \ `compute_at`、`bind`、`unroll`]],
    new: true, w: 0.8pt)

  // 左侧分支总线分别指向 CPU 与 GPU 调度变体，不穿过方框
  line((10.62, 3.32), (10.62, 2.38), (10.85, 2.38), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.46, 3.32), (10.46, 1.02), (10.85, 1.02), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (10.86, 1.82), (13.98, 2.94),
    align(center)[*多核 CPU 调度变体*\ #v(1pt) #tiny[多线程、缓存分块与向量化]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (10.86, 0.45), (13.98, 1.58),
    align(center)[*GPU 加速卡调度变体*\ #v(1pt) #tiny[线程块绑定与共享内存流水]],
    bg: white, c: ink, w: 0.75pt)
})
