// 线程级编程模型（如 CUDA）与块级编程模型（如 Triton）的职责边界及掩码寻址对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧：线程级 SIMT 编程
  rect((0, 0.60), (6.90, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((3.45, 5.40), anchor: "center", [*线程级编程模型（单程序多线程，如 CUDA）*])

  unit(draw, (0.30, 3.72), (6.60, 5.05),
    tiny[*程序员显式管理的硬件细节*\ 手工计算线程束与线程二维坐标 `threadIdx`\ 显式分配共享内存数组并规避 32 路存储体冲突\ 手工插入块内同步屏障与张量核心寄存器片段映射],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.30, 2.05), (6.60, 3.42),
    tiny[*编程粒度示意（每条线程仅持单个标量元素）*\ `tid = blockIdx.x*blockDim.x + threadIdx.x`\ 线程 0 持 `x[0]`，线程 1 持 `x[1]` …… 各自独立分支],
    bg: white, c: ink.lighten(25%), w: 0.75pt)

  unit(draw, (0.30, 0.85), (6.60, 1.85),
    tiny[*工程特征*\ 底层控制力极强，但跨芯片架构迁移须重写核函数逻辑],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  // 右侧：块级 SPMD 编程
  let dx = 7.30
  rect((dx, 0.60), (W, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.45, 5.40), anchor: "center", text(fill: accent)[*块级编程模型（单程序多数据块，如 Triton）*])

  unit(draw, (dx + 0.30, 3.72), (dx + 6.60, 5.05),
    tiny[*程序员只需描述的块级逻辑*\ 按 `program_id` 计算整块指针向量与边界布尔掩码\ 直接对整个数据块执行加乘、矩阵乘与块内归约\ 共享内存暂存、线程束切分与块内屏障交由编译器完成],
    new: true, w: 0.8pt)

  unit(draw, (dx + 0.30, 2.05), (dx + 6.60, 3.42),
    tiny[*尾块边界掩码示意（总长 $N = 1000$，块长 $256$）*\ 实例 `pid = 3` 负责下标 `768..1023`（尾块越界 24 项）\ `mask = offsets < 1000` 屏蔽 `1000..1023` 读写],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (dx + 0.30, 0.85), (dx + 6.60, 1.85),
    tiny[*工程特征*\ 源码紧凑易读，可跨异构加速器重新映射底层线程布局],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[把编程原语从“标量线程”抬升到“张量分块”，使编译器得以在块内部统一规划合并访存、片上缓存与矩阵指令])
})
