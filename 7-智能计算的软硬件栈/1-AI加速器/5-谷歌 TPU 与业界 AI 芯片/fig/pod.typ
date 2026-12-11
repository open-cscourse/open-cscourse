// 从推理芯片到训练芯片：片上结构的三处改动，以及把许多芯片连成一台机器的互连。
// 左边的结构对照 Jouppi 等 ISCA 2017 给出的 TPU v1 框图；右边的规模取自谷歌云 TPU
// 系统架构文档（v4 每片两个张量核、32 GiB HBM、带宽 1200 GB/s，一个 Pod 4096 片，
// 三维环面互连，机架之间用光路交换重新配出子网）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  // 左边：芯片内部从推理到训练的改动
  content((2.6, 3.3), anchor: "north", small[训练芯片在片上做的四处改动])
  unit(draw, (0, 2.1), (5.2, 2.75), [累加器与激活存储并成一块向量存储], new: true)
  unit(draw, (0, 1.25), (5.2, 1.9), [专用的激活流水线换成通用的向量单元], new: true)
  unit(draw, (0, 0.4), (5.2, 1.05), [矩阵单元成为向量单元的协处理器], new: true)
  unit(draw, (0, -0.45), (5.2, 0.2), [片外存储换成 HBM，互连做进芯片], new: true)
  // 右边：一个 Pod
  let x0 = 6.2
  content((x0 + 2.6, 3.3), anchor: "north", small[许多芯片连成一台机器])
  for r in range(3) {
    for c in range(4) {
      let a = (x0 + 0.35 + c * 0.95 + r * 0.26, 0.3 + r * 0.72)
      unit(draw, a, (a.at(0) + 0.72, a.at(1) + 0.52), text(size: 5.5pt)[芯片])
    }
  }
  for r in range(3) {
    for c in range(3) {
      let y = 0.56 + r * 0.72
      line((x0 + 1.07 + c * 0.95 + r * 0.26, y), (x0 + 1.3 + c * 0.95 + r * 0.26, y),
        stroke: 0.8pt + accent)
    }
  }
  for c in range(4) {
    line((x0 + 0.71 + c * 0.95, 0.82), (x0 + 0.97 + c * 0.95, 1.02), stroke: 0.8pt + accent)
    line((x0 + 0.97 + c * 0.95, 1.54), (x0 + 1.23 + c * 0.95, 1.74), stroke: 0.8pt + accent)
  }
  content((x0 + 2.7, -0.15), anchor: "north", small[
    每片芯片自带路由器，邻居之间直连成环面；\ 环面在三个方向上首尾相接，没有中心交换机])
  content((0.0, -1.25), anchor: "north-west", small[
    四处改动各对应训练的一个要求，最后一处把互连从可选项变成第一性约束。])
})
