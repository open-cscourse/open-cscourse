// 第 6 步：真机的层次，数字取自英伟达 A100 架构白皮书。上面是整片，下面是把一个
// 流多处理器拆开。蓝色的几格是模型机里出现过的东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 整片
  content((0.0, 6.4), anchor: "north-west", small[
    GA100 整片：8 个图形处理簇，每簇 8 个纹理处理簇，每簇 2 个流多处理器])
  for g in range(8) {
    rect((g * 0.72, 4.4), (g * 0.72 + 0.66, 6.0), stroke: 0.5pt + ink, fill: grey)
    for t in range(8) {
      rect((g * 0.72 + 0.04, 4.46 + t * 0.19), (g * 0.72 + 0.62, 4.46 + t * 0.19 + 0.15),
        stroke: 0.3pt + luma(160), fill: white)
    }
  }
  content((5.85, 5.2), anchor: "west", small[共 128 个流多处理器，A100 启用 108 个])
  unit(draw, (0, 3.7), (5.72, 4.2), small[40 MB 二级缓存])
  unit(draw, (0, 3.0), (5.72, 3.5), small[40 GB HBM2，1555 GB/s])
  content((5.85, 3.85), anchor: "west", small[
    峰值单精度算力 108 × 64 × 2 × 1.41 GHz ≈ 19.5 TFLOPS])
  // 一个 SM
  content((0.0, 2.5), anchor: "north-west", small[
    一个流多处理器：四个处理块各有自己的线程束调度器和寄存器堆])
  for p in range(4) {
    let x = p * 2.95
    rect((x, 0.95), (x + 2.85, 2.1), stroke: 0.7pt + accent, fill: accent.lighten(92%))
    content((x + 1.425, 1.93), tiny[线程束调度器与 L0 指令缓存])
    content((x + 1.425, 1.68), tiny[64 KB 寄存器堆])
    content((x + 1.425, 1.43), tiny[16 个 FP32，16 个 INT32])
    content((x + 1.425, 1.18), tiny[8 个 FP64，1 个张量核心])
  }
  unit(draw, (0, 0.2), (11.7, 0.7), small[192 KB，一级缓存与共享内存合用], new: true)
  content((0, -0.1), anchor: "north-west", small[
    每个流多处理器有 64 个线程束槽位、2048 个线程上下文、65536 个 32 位寄存器。\
    模型机里那个“一拍挑一个线程束发射”的槽，在真机上每个 SM 有四个，\
    各管自己分区里的 16 个槽位。])
})
