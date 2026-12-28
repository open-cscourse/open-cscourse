// stage 0 块级核函数语言（Triton / TileLang）自动合成片上排布并在共享内存硬边界内调优
// stage 1 工业算子库多算法分派（左）与非 GPU 专用架构昇腾 Ascend C 三级队列流水（右）
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 0.96cm, {
    import draw: *
    unit(draw, (0.0, 1.25), (3.85, 4.72),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[块级核函数（Triton / TileLang）]]\
        #v(3pt)
        #tiny[编程粒度从单根标量线程]\
        #tiny[抬升为二维数据块 `BLOCK_M × BLOCK_N`]\
        #v(4pt)
        #tiny[开发者只写块级指针偏移、掩码加载]\
        #tiny[`tl.dot` 矩阵乘累加与在线归约循环]\
        #tiny[免除手写线程束编号与底层汇编]
      ], new: true)

    unit(draw, (4.55, 1.25), (8.75, 4.72),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[编译器层间下降（TTIR 至 TTGIR）]]\
        #v(3pt)
        #tiny[自动推导 128 位连续合并向量访存]\
        #tiny[自动为共享内存注入异或 Swizzle 排布]\
        #v(4pt)
        #tiny[将块级点积切分进张量核心寄存器片段]\
        #tiny[自动插入异步拷贝指令与满空同步屏障]
      ], new: true)

    unit(draw, (9.45, 1.25), (13.55, 4.72),
      align(center)[
        #small[#text(weight: "bold")[片上容量墙内的自动调优]]\
        #v(3pt)
        #tiny[搜索 $(B_M, B_N, B_K)$ 与流水级数 $S$]\
        #v(4pt)
        #tiny[#text(fill: warn, weight: "bold")[硬约束 $S times$ 单级块字节 $<=$ 164 KiB]]\
        #tiny[分块过大或级数过深会超出共享内存上限]\
        #tiny[或致寄存器溢出，令驻留并发显著下降]
      ])

    line((3.85, 2.98), (4.55, 2.98), stroke: 1.05pt + accent, mark: arrow(accent))
    line((8.75, 2.98), (9.45, 2.98), stroke: 1.05pt + accent, mark: arrow(accent))

    rect((0.0, 0.18), (13.55, 0.96), radius: 0.1, stroke: 0.85pt + ink, fill: luma(246))
    content((6.78, 0.57),
      small[编译器接管了琐碎易错的线程映射与屏障细节，调优目标依然回到片上截留复用与流水深度平衡])
  })
} else {
  canvas(length: 0.96cm, {
    import draw: *
    // 左半栏 工业级算子库分层分派架构（0.0 到 6.25）
    rect((0.0, 0.2), (6.25, 4.85), radius: 0.12, stroke: 0.9pt + ink, fill: luma(248))
    content((3.12, 4.58), text(size: 6.5pt, weight: "bold")[工业级算子库多算法分派（cuBLAS / CANN）])

    unit(draw, (0.28, 3.48), (5.98, 4.22),
      align(center)[#small[算子描述符与调用方显存工作区预算]], bg: white)

    unit(draw, (0.28, 2.15), (5.98, 3.12),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[启发式剪枝与实测缓存分派器]]\
        #tiny[查验指针 16 字节对齐、形状长宽比与片上容量]
      ], new: true, bg: white)

    unit(draw, (0.28, 0.45), (5.98, 1.78),
      align(center)[
        #small[多引擎微内核池与四级工程验证]\
        #tiny[标准分块 / 瘦长 Split-K / 隐式 GEMM / Winograd]\
        #tiny[经单算子双精度比对至整网收敛验收后交付]
      ], bg: white)

    line((3.12, 3.48), (3.12, 3.12), stroke: 0.85pt + accent, mark: arrow(accent))
    line((3.12, 2.15), (3.12, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))

    // 右半栏 非 GPU 专用架构昇腾 Ascend C 三级队列流水（6.65 到 13.55）
    rect((6.65, 0.2), (13.55, 4.85), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(95%))
    content((10.1, 4.58), text(size: 6.5pt, weight: "bold", fill: accent)[昇腾 Ascend C 显式存储与三级队列流水])

    unit(draw, (6.9, 2.35), (8.35, 4.15),
      align(center)[#small[片外显存]\ #tiny[`Global`]\ #tiny[`Tensor`]], bg: white)

    unit(draw, (8.75, 3.42), (10.55, 4.22),
      align(center)[#small[#text(fill: accent, weight: "bold")[搬入 CopyIn]]\ #tiny[`TQue` 双缓冲]], new: true, bg: white)

    unit(draw, (10.95, 2.35), (13.32, 4.22),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[计算 Compute]]\
        #tiny[片上便笺 `LocalTensor`]\
        #tiny[Cube 与 Vector 单元]\
        #tiny[累加与融合不出片]
      ], new: true, bg: white)

    unit(draw, (8.75, 2.28), (10.55, 3.08),
      align(center)[#small[#text(fill: accent, weight: "bold")[搬出 CopyOut]]\ #tiny[`TQue` 双缓冲]], new: true, bg: white)

    line((8.35, 3.82), (8.75, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))
    line((10.55, 3.82), (10.95, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))
    line((10.95, 2.68), (10.55, 2.68), stroke: 0.85pt + accent, mark: arrow(accent))
    line((8.75, 2.68), (8.35, 2.68), stroke: 0.85pt + accent, mark: arrow(accent))

    unit(draw, (6.9, 0.45), (13.32, 1.88),
      align(center)[
        #small[不设硬件隐式缓存，改由软件显式管理便笺与队列]\
        #tiny[同样靠片上紧致存储截住复用，靠双缓冲队列藏住搬运]
      ], bg: white)
  })
}
