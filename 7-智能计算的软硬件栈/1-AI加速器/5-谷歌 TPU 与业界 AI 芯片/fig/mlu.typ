// 寒武纪 MLU 的层次：核、簇、芯片。结构按寒武纪公开的 BANG C 编程指南与开发者手册绘制，
// 不标具体容量，因为各代产品的容量不同。右边是同一套结构往上叠的分形观点。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  // 一个核的内部
  unit(draw, (0, 0), (3.5, 2.9), none)
  content((1.75, 2.75), anchor: "north", small[一个 MLU 核])
  unit(draw, (0.2, 1.75), (3.3, 2.35), [控制单元取指、译码\ 并分发到各队列], new: true)
  unit(draw, (0.2, 0.95), (1.65, 1.55), [标量、向量\ 与张量单元])
  unit(draw, (1.85, 0.95), (3.3, 1.55), [神经元存储\ 与权值存储])
  unit(draw, (0.2, 0.15), (3.3, 0.85), [两类搬运队列\ 分管片外与片上各级], new: true)
  // 一个簇
  unit(draw, (4.3, 0), (8.6, 2.9), none)
  content((6.45, 2.75), anchor: "north", small[一个簇])
  for i in range(4) {
    unit(draw, (4.5 + i * 1.0, 1.55), (4.5 + i * 1.0 + 0.85, 2.35), [核])
  }
  unit(draw, (4.5, 1.0), (8.4, 1.45), [簇内共享的便笺存储], new: true)
  unit(draw, (4.5, 0.15), (8.4, 0.85), [存储核只负责搬运，\ 不做向量与张量运算], new: true)
  for i in range(4) { line((4.925 + i * 1.0, 1.55), (4.925 + i * 1.0, 1.45), stroke: 0.8pt + ink) }
  line((3.5, 1.45), (4.3, 1.45), stroke: 1pt + ink, mark: ar)
  // 芯片与更上层
  unit(draw, (9.4, 0), (12.4, 2.9), none)
  content((10.9, 2.75), anchor: "north", small[一块芯片])
  for r in range(2) {
    for c in range(2) {
      unit(draw, (9.6 + c * 1.45, 0.95 + r * 0.85), (9.6 + c * 1.45 + 1.3, 0.95 + r * 0.85 + 0.65),
        [簇])
    }
  }
  unit(draw, (9.6, 0.2), (12.2, 0.75), [片上互连与全局存储])
  line((8.6, 1.45), (9.4, 1.45), stroke: 1pt + ink, mark: ar)
  content((0.0, -0.3), anchor: "north-west", small[
    每一层都由控制、存储、搬运与若干个下一层的节点构成。])
})
