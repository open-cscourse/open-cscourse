// 抽象硬件模型：程序看得见的那部分硬件，以及语言里对应的名字。
// 蓝色是程序能直接指挥的部件，灰色是程序管不着的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 主机
  unit(draw, (0, 2.4), (1.8, 4.2), align(center)[主机\ 准备数据\ 下发核函数\ 等队列])
  line((1.8, 3.3), (2.35, 3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  content((2.07, 3.4), anchor: "south", text(size: 5.5pt)[队列])
  // 设备
  rect((2.35, 1.4), (12.4, 5.1), radius: 0.12, stroke: 0.9pt + ink, fill: white)
  content((2.5, 4.95), anchor: "north-west", small[设备：四个核，一个共享的片外端口])
  // 核 0 的内部
  rect((2.6, 1.65), (7.5, 4.5), radius: 0.1, stroke: 0.7pt + ink, fill: luma(248))
  content((2.75, 4.35), anchor: "north-west", text(size: 5.5pt)[核 0，`taskId` 取 0])
  unit(draw, (2.8, 3.2), (4.3, 4.15), text(size: 5.5pt)[输入便笺\ `__nram__`\ 64 KiB], new: true)
  unit(draw, (4.45, 3.2), (5.95, 4.15), text(size: 5.5pt)[权重便笺\ `__wram__`\ 64 KiB], new: true)
  unit(draw, (6.1, 3.2), (7.35, 4.15), text(size: 5.5pt)[输出便笺\ `__oram__`\ 32 KiB], new: true)
  unit(draw, (2.8, 1.85), (4.9, 2.95), text(size: 6pt)[16×16 矩阵阵列\ `__mma`], new: true)
  unit(draw, (5.05, 1.85), (6.4, 2.95), text(size: 6pt)[向量单元\ `__relu`], new: true)
  unit(draw, (6.55, 1.85), (7.35, 2.95), text(size: 6pt)[标量单元\ 算地址], new: true)
  // 另外三个核
  for i in range(3) {
    let x = 7.7 + i * 1.6
    rect((x, 1.65), (x + 1.45, 4.5), radius: 0.1, stroke: 0.7pt + ink, fill: luma(248))
    content((x + 0.72, 3.1), align(center, text(size: 6pt)[核 #(i + 1)\ 三块便笺\ 矩阵阵列\ 向量单元]))
  }
  // 片外主存与端口
  unit(draw, (2.6, 0.25), (12.4, 0.95), [片外主存：输入、权重、输出三个张量])
  for i in range(4) {
    let x = 3.9 + i * 1.6
    line((x, 1.65), (x, 0.95), stroke: 0.7pt + ink,
      mark: (start: ">", end: ">", fill: ink, scale: 0.45))
  }
  content((8.45, 1.3), anchor: "west", text(size: 5.5pt)[四个核共用的端口，每周期 16 字节，`__memcpy`])
})
