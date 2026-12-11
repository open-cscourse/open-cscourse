// 本书这台机器的一个核与一个达芬奇 AI Core 逐部件对照。虚线连起互相对应的部件。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lx0 = 0.0
  let lx1 = 5.2
  let rx0 = 8.0
  let rx1 = 13.6
  content(((lx0 + lx1) / 2, 5.95), strong(small[本书这台机器的一个核]))
  content(((rx0 + rx1) / 2, 5.95), strong(small[达芬奇 AI Core]))
  let rows = (
    (5.05, 5.6, [标量单元算地址、推进循环], [标量单元算地址，带通用与专用寄存器]),
    (4.15, 4.85, [16×16 脉动阵列\ 每拍 256 次乘加], [16³ Cube 与 16×16 个累加器\ 每拍 4096 次 FP16 乘加]),
    (3.35, 3.95, [16 通道向量单元], [8×16 向量单元，另有激活与排序等函数]),
    (2.15, 3.15, [输入、权重、输出三块便笺\ 各一个每拍 64 字节的端口],
      [L1 缓冲 1 MB；L0A 与 L0B 各 64 KB；\ L0C 256 KB；统一缓冲 256 KB]),
    (1.35, 1.95, [搬运引擎按跨步搬一块数据], [存储转换单元在搬运时随路做展开与转置]),
    (0.5, 1.1, [一条指令队列，一个同步原语], [矩阵、向量、存储转换三条队列与事件同步]),
  )
  for (y0, y1, l, r) in rows {
    unit(draw, (lx0, y0), (lx1, y1), small(align(center, l)))
    unit(draw, (rx0, y0), (rx1, y1), small(align(center, r)), new: true)
    line((lx1, (y0 + y1) / 2), (rx0, (y0 + y1) / 2), stroke: (dash: "dashed", paint: luma(150), thickness: 0.6pt))
  }
})
