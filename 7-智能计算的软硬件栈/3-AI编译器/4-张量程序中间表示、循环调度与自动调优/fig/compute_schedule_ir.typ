// 7.3.4 计算与调度分离及 TensorIR 时空隔离块架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏 声明式计算定义
  box_node(draw, (0.0, 0.2), (5.4, 6.6), [], tone: "grey")
  content((2.7, 6.12), anchor: "center", small[声明式计算定义])
  box_node(draw, (0.28, 3.3), (5.12, 5.55),
    small[张量表达式 TE \ $C[i, j] = sum_k A[i, k] B[k, j]$ \ $Y[i, j] = max(0, C + D)$],
    tone: "grey", bg: white)
  box_node(draw, (0.28, 0.65), (5.12, 2.85),
    small[纯函数无副作用 \ 区分空间轴与归约轴 \ 不含循环与硬件细节],
    tone: "blue", bg: white)

  line((5.4, 3.4), (6.05, 3.4), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  // 中栏 TensorIR
  box_node(draw, (6.05, 0.2), (12.0, 6.6), [], tone: "blue")
  content((9.025, 6.12), anchor: "center", small(text(fill: c_blue)[张量程序 IR（TensorIR）]))
  box_node(draw, (6.38, 3.45), (11.67, 5.55),
    small[`Block "matmul"` 契约 \ 空间 `vi, vj` 与归约 `vk` \ `reads(A, B)` 与 `writes(C)`],
    tone: "blue", bg: white)
  line((9.025, 3.45), (9.025, 2.85), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
  box_node(draw, (6.38, 0.65), (11.67, 2.85),
    small[`Block "bias_relu"` 契约 \ 纯空间迭代元 `vi, vj` \ 增量校验读写子域契约],
    tone: "green", bg: white)

  line((12.0, 3.4), (12.65, 3.4), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  // 右栏 调度树与硬件变体
  box_node(draw, (12.65, 0.2), (17.8, 6.6), [], tone: "grey")
  content((15.225, 6.12), anchor: "center", small[调度树与多硬件派生])
  box_node(draw, (12.95, 4.2), (17.5, 5.55),
    small[正交调度原语链 \ `split` / `reorder` / `bind`],
    tone: "orange")
  line((14.1, 4.2), (14.1, 3.75), stroke: 0.8pt + c_blue, mark: arrow(c_blue))
  line((16.4, 4.2), (16.4, 3.75), stroke: 0.8pt + c_green, mark: arrow(c_green))
  box_node(draw, (12.95, 2.3), (17.5, 3.75),
    small[多核 CPU 调度变体 \ 缓存分块与向量化],
    tone: "blue", bg: white)
  box_node(draw, (12.95, 0.65), (17.5, 2.08),
    small[GPU 加速卡调度变体 \ 线程块与共享内存流水],
    tone: "green", bg: white)
})
