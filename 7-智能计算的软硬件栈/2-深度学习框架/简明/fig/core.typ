// 贯穿全节的核心直观模型，一张带元数据张量的有向无环计算图在三个阶段的演进。
// stage 0 模块树、带元数据张量与二级算子分派骨架
// stage 1 同一张图逆着拓扑序回传伴随梯度并在分叉处累加
// stage 2 整图下沉消除主机发射气泡，净化为无副作用静态单赋值图级中间表示移交编译器
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 1cm, {
    import draw: *
    // 顶部 模块树与优化器并列协作
    rect((0.0, 3.65), (7.65, 4.88), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(95%))
    content((0.22, 4.60), anchor: "west", text(size: 6.5pt, weight: "bold", fill: accent)[嵌套模块树（Module）递归汇总全网状态])
    unit(draw, (0.22, 3.80), (3.75, 4.35), tiny[可训练参数 W 与 b（梯度更新）], new: true, bg: white)
    unit(draw, (3.95, 3.80), (7.45, 4.35), tiny[缓冲区均值与掩码（随设备迁移）], bg: white)

    unit(draw, (9.00, 3.65), (13.35, 4.88),
      align(center)[#text(size: 6.5pt, weight: "bold", fill: accent)[独立优化器（Optimizer）]\ #tiny[维护动量或一阶与二阶矩状态]\ #tiny[按参数与梯度列表原地更新]],
      new: true)
    line((7.65, 4.25), (9.00, 4.25), stroke: 0.9pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.55))
    content((8.325, 4.44), anchor: "south", tiny[参数与梯度])

    // 中部 带元数据张量串联的前向数据流
    unit(draw, (0.0, 2.15), (2.20, 3.05), align(center)[输入张量 $X$\ #tiny[(B,I) 步长 (I,1)]])
    unit(draw, (2.72, 2.15), (4.55, 3.05), align(center)[矩阵乘\ #tiny[MatMul $X W$]], new: true)
    unit(draw, (5.07, 2.15), (7.12, 3.05), align(center)[广播偏置加\ #tiny[Add $+ b$ (0,1)]], new: true)
    unit(draw, (7.64, 2.15), (9.45, 3.05), align(center)[逐元素激活\ #tiny[ReLU]], new: true)
    unit(draw, (9.97, 2.15), (13.35, 3.05), align(center)[标量损失 $L$\ #tiny[元数据 shape/stride/dtype/dev]])

    line((2.20, 2.60), (2.72, 2.60), stroke: 0.85pt + ink, mark: arrow(ink))
    line((4.55, 2.60), (5.07, 2.60), stroke: 0.85pt + ink, mark: arrow(ink))
    line((7.12, 2.60), (7.64, 2.60), stroke: 0.85pt + ink, mark: arrow(ink))
    line((9.45, 2.60), (9.97, 2.60), stroke: 0.85pt + ink, mark: arrow(ink))
    // 参数喂入算子
    line((1.95, 3.80), (1.95, 3.36), (3.63, 3.36), (3.63, 3.05), stroke: 0.75pt + accent, mark: arrow(accent))
    line((3.05, 3.80), (3.05, 3.22), (6.09, 3.22), (6.09, 3.05), stroke: 0.75pt + accent, mark: arrow(accent))

    // 底部 二级算子分派表与按设备隔离的缓存式内存池
    rect((0.0, 0.20), (13.35, 1.55), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(95%))
    unit(draw, (0.22, 0.42), (4.45, 1.32),
      align(center)[#small[第一级运行时分派表]\ #tiny[按 (算子标识, 设备或分派键) 查指针]], new: true, bg: white)
    unit(draw, (4.85, 0.42), (8.48, 1.32),
      align(center)[#small[第二级类型分派与核函数]\ #tiny[按 dtype 跳入 CPU / GPU / NPU 流]], new: true, bg: white)
    unit(draw, (8.88, 0.42), (13.13, 1.32),
      align(center)[#small[按设备隔离的缓存式内存池]\ #tiny[空闲块链表原地复用，免除驱动同步]], new: true, bg: white)
    line((4.45, 0.87), (4.85, 0.87), stroke: 0.85pt + accent, mark: arrow(accent))
    line((8.48, 0.87), (8.88, 0.87), stroke: 0.85pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.55))
    for x in (3.63, 6.09, 8.54) {
      line((x, 2.15), (x, 1.55), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
    }
  })
} else if stage == 1 {
  canvas(length: 1cm, {
    import draw: *
    content((0.0, 4.88), anchor: "west", text(size: 6.8pt, weight: "bold", fill: ink)[前向拓扑求值并暂存必要激活（灰），逆拓扑序一次回传全部伴随梯度（蓝）])

    // 前向行
    unit(draw, (0.0, 3.45), (1.85, 4.35), align(center)[输入 $X$\ #tiny[(B,I)]])
    unit(draw, (2.38, 3.45), (4.62, 4.35), align(center)[矩阵乘\ #tiny[$Z_1 = X W$]])
    unit(draw, (5.15, 3.45), (7.32, 4.35), align(center)[广播加\ #tiny[$Z_2 = Z_1 + b$]])
    unit(draw, (7.85, 3.45), (10.22, 4.35), align(center)[激活与残差合流\ #tiny[$A = "ReLU"(Z_2) + X$]])
    unit(draw, (10.75, 3.45), (13.25, 4.35), align(center)[标量损失 $L$\ #tiny[种子 $overline(L) = 1$]])

    line((1.85, 3.90), (2.38, 3.90), stroke: 0.8pt + ink, mark: arrow(ink))
    line((4.62, 3.90), (5.15, 3.90), stroke: 0.8pt + ink, mark: arrow(ink))
    line((7.32, 3.90), (7.85, 3.90), stroke: 0.8pt + ink, mark: arrow(ink))
    line((10.22, 3.90), (10.75, 3.90), stroke: 0.8pt + ink, mark: arrow(ink))
    // 残差跳连分叉示意 X 同时流向两处
    line((0.92, 4.35), (0.92, 4.62), (9.03, 4.62), (9.03, 4.35), stroke: 0.75pt + ink, mark: arrow(ink))

    // 暂存激活虚线向下喂给反向节点（路径避开标签文字）
    line((1.45, 3.45), (1.45, 2.52), (3.50, 2.52), (3.50, 2.20), stroke: (paint: warn, thickness: 0.7pt, dash: "dashed"), mark: arrow(warn))
    line((6.55, 3.45), (6.55, 2.52), (9.03, 2.52), (9.03, 2.20), stroke: (paint: warn, thickness: 0.7pt, dash: "dashed"), mark: arrow(warn))
    content((5.25, 2.95), box(fill: white, inset: 2pt, text(size: 5.8pt, fill: warn)[暂存前向激活与权重引用（版本号校验防原地改写破坏）]))

    // 反向行（从右向左）
    unit(draw, (10.75, 1.05), (13.25, 2.20), align(center)[反向起点\ #tiny[$overline(L) = 1$]], new: true)
    unit(draw, (7.85, 1.05), (10.22, 2.20), align(center)[激活反向 VJP\ #tiny[$overline(Z)_2 = overline(A) dot.o bold(1)_(Z_2 > 0)$]], new: true)
    unit(draw, (5.15, 1.05), (7.32, 2.20), align(center)[广播对偶归约\ #tiny[$overline(b)_j = sum_i (overline(Z)_2)_(i j)$]], new: true)
    unit(draw, (2.38, 1.05), (4.62, 2.20), align(center)[两次转置矩阵乘\ #tiny[$overline(X)_1 = overline(Z)_1 W^top$]\ #tiny[$overline(W) = X^top overline(Z)_1$]], new: true)
    unit(draw, (0.0, 1.05), (1.85, 2.20), align(center)[多路梯度累加\ #tiny[$overline(X) = overline(X)_1 + overline(A)$]], new: true)

    line((10.75, 1.62), (10.22, 1.62), stroke: 1.0pt + accent, mark: arrow(accent))
    line((7.85, 1.62), (7.32, 1.62), stroke: 1.0pt + accent, mark: arrow(accent))
    line((5.15, 1.62), (4.62, 1.62), stroke: 1.0pt + accent, mark: arrow(accent))
    line((2.38, 1.62), (1.85, 1.62), stroke: 1.0pt + accent, mark: arrow(accent))
    // 残差支路反向直达累加
    line((9.03, 1.05), (9.03, 0.65), (0.92, 0.65), (0.92, 1.05), stroke: 0.9pt + accent, mark: arrow(accent))
    content((5.1, 0.48), anchor: "north", text(size: 5.8pt, fill: accent)[逆拓扑序保证分叉节点收齐全部下游分支并执行 += 累加，总复杂度 $O(V + E)$，反向矩阵乘次数约为前向两倍])
  })
} else {
  canvas(length: 1cm, {
    import draw: *
    // 上半部分 8 个 3 微秒小核函数的动态发射气泡对比整图下沉
    content((0.0, 4.95), anchor: "west", text(size: 6.6pt, weight: "bold", fill: ink)[8 个 3 μs 小核函数调度对比（单算子主机解释分派 12 μs，整图下沉单次触发 5 μs）])
    let x0 = 1.92
    let u = 0.078
    content((x0 - 0.12, 4.35), anchor: "east", tiny[逐算子异步发射])
    for i in range(8) {
      let hs = i * 12.0
      let ds = (i + 1) * 12.0
      rect((x0 + hs * u, 4.38), (x0 + (hs + 12.0) * u, 4.60), fill: grey, stroke: 0.35pt + ink)
      rect((x0 + ds * u, 4.08), (x0 + (ds + 3.0) * u, 4.32), fill: accent, stroke: 0.35pt + ink)
      if i < 7 {
        rect((x0 + (ds + 3.0) * u, 4.08), (x0 + (ds + 12.0) * u, 4.32), fill: warn.lighten(82%), stroke: 0.25pt + warn)
      }
    }
    content((x0 + 99.0 * u + 0.14, 4.32), anchor: "west", text(size: 5.8pt, fill: warn)[99 μs（含 63 μs 气泡）])

    content((x0 - 0.12, 3.55), anchor: "east", tiny[整图下沉触发])
    rect((x0, 3.44), (x0 + 5.0 * u, 3.70), fill: grey, stroke: 0.35pt + ink)
    for i in range(8) {
      let ds = 5.0 + i * 3.0
      rect((x0 + ds * u, 3.44), (x0 + (ds + 3.0) * u, 3.70), fill: accent, stroke: 0.35pt + ink)
    }
    content((x0 + 29.0 * u + 0.14, 3.57), anchor: "west", text(size: 5.8pt, weight: "bold", fill: accent)[29 μs（零气泡，快 3.4 倍，但各核间仍往返片外显存）])

    // 下半部分 净化后的无副作用 SSA 图级 IR 移交 7.3 AI 编译器
    rect((0.0, 0.30), (9.35, 2.85), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(95%))
    content((0.20, 2.58), anchor: "west", text(size: 6.5pt, weight: "bold", fill: accent)[框架向编译器移交无副作用的静态单赋值图级中间表示（SSA Graph IR）])

    unit(draw, (0.25, 1.35), (2.15, 2.20), align(center)[占位符节点\ #tiny[$X, W, b$ 元数据]], bg: white, new: true)
    unit(draw, (2.60, 1.35), (4.65, 2.20), align(center)[前向纯算子链\ #tiny[原地改写已函数化]], bg: white, new: true)
    unit(draw, (5.10, 1.35), (7.05, 2.20), align(center)[联合反向子图\ #tiny[转置乘与归约节点]], bg: white, new: true)
    unit(draw, (7.45, 1.35), (9.12, 2.20), align(center)[状态更新出口\ #tiny[新张量统一写回]], bg: white, new: true)

    line((2.15, 1.78), (2.60, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))
    line((4.65, 1.78), (5.10, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))
    line((7.05, 1.78), (7.45, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))
    // 控制依赖边示意
    line((3.62, 1.35), (3.62, 0.82), (8.28, 0.82), (8.28, 1.35),
      stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))
    content((5.95, 0.68), anchor: "north", tiny[实线数据依赖边定生命周期，虚线控制依赖边锚定副作用与原地更新时序])

    // 右侧 AI 编译器承接框
    unit(draw, (10.15, 0.55), (13.35, 2.60),
      align(center)[#text(size: 6.8pt, weight: "bold", fill: accent)[AI 编译器]\ #v(2pt) #tiny[代数化简与子图改写]\ #tiny[跨算子核融合留驻片上]\ #tiny[全局静态显存复用规划]\ #tiny[生成目标硬件机器码]],
      new: true)
    line((9.35, 1.58), (10.15, 1.58), stroke: 1.2pt + accent, mark: arrow(accent))
  })
}
