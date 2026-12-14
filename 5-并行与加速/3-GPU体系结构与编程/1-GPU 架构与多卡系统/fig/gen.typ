// 代际演进里变的和不变的。竖条是每代数据中心芯片的流多处理器个数，下面一行是这一代
// 新加的机制。数字取自英伟达 Fermi、Kepler、Pascal、Volta、Ampere 几份架构白皮书。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let gens = ((0, [Fermi\ 2010], 16, [双线程束调度器\ 可配置的共享存储\ 与一级缓存]),
    (1, [Kepler\ 2012], 15, [动态并行\ Hyper-Q\ 每 SM 2048 线程]),
    (2, [Maxwell\ 2014], 24, [四分块的 SM\ 共享内存与一级\ 缓存分开]),
    (3, [Pascal\ 2016], 56, [HBM2\ NVLink\ 统一内存]),
    (4, [Volta\ 2017], 80, [独立线程调度\ 首代张量核心\ 整数与浮点分离]),
    (5, [Ampere\ 2020], 108, [TF32 与 BF16\ 2 比 4 结构化稀疏\ 多实例切分]))
  let h(n) = n / 108.0 * 3.2
  for (i, name, sm, new) in gens {
    let x = i * 2.1
    rect((x + 0.25, 1.9), (x + 1.45, 1.9 + h(sm)), stroke: 0.6pt + accent.darken(10%),
      fill: accent.lighten(78%))
    content((x + 0.85, 1.9 + h(sm) + 0.1), anchor: "south", tiny[#sm])
    content((x + 0.85, 1.8), anchor: "north", small(name))
    content((x + 0.85, 1.15), anchor: "north", tiny(new))
  }
  content((0.25, 5.5), anchor: "west", small[数据中心产品上的流多处理器个数])
  line((0, 1.9), (12.5, 1.9), stroke: 0.8pt + ink)
  // 不变的那一条
  rect((0, -0.6), (12.5, -0.05), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((6.25, -0.325),
    small[不变的：线程束 32 条线程；每个流多处理器 64 个线程束槽位、256 KB 寄存器堆])
  content((0, -0.9), anchor: "north-west", small[
    竖条的高度是各代数据中心芯片的流多处理器个数，A100 的 108 个是启用数，整片有 128 个。\
    流多处理器内部的形状几乎没有变，近十几年的算力增长主要来自它的个数和张量核心。])
})
