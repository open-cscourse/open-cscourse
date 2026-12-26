// 从高层块级表示 TTIR 到设备级布局表示 TTGIR 及无冲突共享内存转换的下降流水线示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.50
  let gap = 0.36
  let W = 3 * cw + 2 * gap  // 14.22 cm

  // 阶段 1：TTIR
  let x1 = 0
  rect((x1, 0.60), (x1 + cw, 5.40), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x1 + cw / 2, 5.05), anchor: "center", text(fill: accent)[*1. 高层块级表示（TTIR）*])
  unit(draw, (x1 + 0.22, 3.30), (x1 + cw - 0.22, 4.68),
    tiny[*与硬件线程解耦的块语义*\ 直接操作 `tensor<128x64xf16>`\ 含块指针、`tl.load`、`tl.dot`\ 与归约，不含线程束或共享内存],
    bg: white, c: accent, w: 0.75pt)
  unit(draw, (x1 + 0.22, 0.95), (x1 + cw - 0.22, 2.95),
    tiny[*编译期块级优化*\ 依 `constexpr` 展开静态循环\ 消除死代码与公共子表达式\ 识别连续访存步长与对齐属性],
    bg: white, c: ink.lighten(30%), w: 0.75pt)

  // 阶段 2：TTGIR
  let x2 = cw + gap
  rect((x2, 0.60), (x2 + cw, 5.40), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x2 + cw / 2, 5.05), anchor: "center", text(fill: accent)[*2. 设备布局表示（TTGIR）*])
  unit(draw, (x2 + 0.22, 3.30), (x2 + cw - 0.22, 4.68),
    tiny[*显式编码块到线程布局*\ `#blocked` 连续合并读全局内存\ `#shared` 异或交错消存储体冲突\ `#mma` 对齐矩阵单元寄存器片段],
    new: true, w: 0.8pt)
  unit(draw, (x2 + 0.22, 0.95), (x2 + cw - 0.22, 2.95),
    tiny[*布局转换与流水线织入*\ 仅在布局不兼容处插入转换\ 消除冗余寄存器与共享内存往返\ 按 `num_stages` 编排预取缓冲],
    bg: white, c: accent, w: 0.75pt)

  // 阶段 3：后端指令
  let x3 = 2 * (cw + gap)
  rect((x3, 0.60), (x3 + cw, 5.40), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((x3 + cw / 2, 5.05), anchor: "center", text(fill: warn)[*3. 底层目标代码生成*])
  unit(draw, (x3 + 0.22, 3.30), (x3 + cw - 0.22, 4.68),
    tiny[*向量化与硬件原语下降*\ 对齐指针生成 128 位宽加载指令\ `#mma` 下降为硬件矩阵乘累加\ 插入最小必需的块内同步屏障],
    bg: white, c: warn, w: 0.75pt)
  unit(draw, (x3 + 0.22, 0.95), (x3 + cw - 0.22, 2.95),
    tiny[*多后端二进制与编译缓存*\ 经 LLVM IR 生成目标芯片指令\ 按类型、对齐与常量键写入缓存\ 后续同形态调用直接微秒级启动],
    bg: white, c: warn, w: 0.75pt)

  line((x1 + cw, 3.05), (x2, 3.05), stroke: 0.9pt + accent, mark: arrow(accent))
  line((x2 + cw, 3.05), (x3, 3.05), stroke: 0.9pt + warn, mark: arrow(warn))

  content((W / 2, 0.18), anchor: "center",
    small[TTGIR 把“块内元素怎样分给各线程与片上存储体”变成编译器可推导改写的类型属性，是兼顾简洁与高性能的核心])
})
