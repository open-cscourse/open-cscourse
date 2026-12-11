// 前面几个小节搭起来的那台机器，以及本小节六条路线各自改动它的哪一部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let tag(x, y, n) = {
    circle((x, y), radius: 0.19, fill: accent, stroke: none)
    content((x, y), text(size: 6pt, fill: white, weight: "bold")[#n])
  }
  // 核 0 的内部：三块便笺、矩阵阵列、向量单元、标量控制
  rect((0.2, 2.2), (6.4, 5.5), radius: 0.14, stroke: 1pt + ink, fill: luma(250))
  content((6.2, 5.35), anchor: "north-east", small[核 0])
  unit(draw, (0.5, 4.3), (2.4, 4.95), small[输入便笺])
  unit(draw, (2.6, 4.3), (4.3, 4.95), small[权重便笺])
  unit(draw, (4.5, 4.3), (6.1, 4.95), small[输出便笺])
  unit(draw, (0.5, 2.6), (3.1, 3.9), small[矩阵阵列\ 16 × 16])
  unit(draw, (3.3, 2.6), (4.6, 3.9), small[向量\ 单元])
  unit(draw, (4.8, 2.6), (6.1, 3.9), small[标量控制\ 与地址\ 生成])
  for x in (1.45, 3.45, 5.3) { line((x, 4.3), (x, 3.9), stroke: 0.8pt + ink, mark: arrow(ink)) }
  // 另外三个核
  for k in range(3) {
    rect((6.7 + k * 0.78, 2.2), (6.7 + k * 0.78 + 0.62, 5.5), radius: 0.1,
      stroke: 0.8pt + ink, fill: luma(240))
    content((7.01 + k * 0.78, 3.85), small[核 #(k + 1)])
  }
  // 搬运引擎、片外端口与主存
  unit(draw, (1.4, 1.25), (4.0, 1.8), small[搬运引擎])
  unit(draw, (4.4, 1.25), (7.6, 1.8), small[片外端口 16 字节每周期])
  unit(draw, (2.6, 0.4), (6.4, 0.95), small[片外主存])
  line((2.7, 2.2), (2.7, 1.8), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.0, 2.2), (6.0, 1.8), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.0, 1.53), (4.4, 1.53), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.6, 1.25), (4.6, 0.95), stroke: 0.8pt + ink, mark: arrow(ink))
  for k in range(3) { line((7.01 + k * 0.78, 2.2), (7.01 + k * 0.78, 1.53), stroke: 0.6pt + ink) }
  line((7.01, 1.53), (7.57, 1.53), stroke: 0.6pt + ink)
  // 六条路线的标号，放在它们改动的那个部件旁边
  tag(2.7, 2.03, 1)    // 核与片外之间：中间结果不再出片
  tag(6.25, 4.62, 2)   // 便笺与分块的参数
  tag(3.45, 4.1, 3)    // 权重便笺与阵列之间：乘加搬进存储阵列
  tag(1.45, 4.1, 4)    // 阵列入口：选数模块
  tag(0.62, 5.1, 5)    // 三块便笺整体：改成与核共享的 L1
  tag(2.85, 2.8, 6)    // 阵列内部：换数据通路
  // 右侧图例
  let lx = 9.3
  let item(y, n, name) = {
    tag(lx, y, n)
    content((lx + 0.35, y), anchor: "west", small(name))
  }
  content((lx - 0.2, 5.35), anchor: "west", strong(small[本小节的六条路线]))
  item(4.75, 1, [可重构数据流与流式执行])
  item(4.2, 2, [空间架构与设计空间探索])
  item(3.65, 3, [存内计算等新型计算范式])
  item(3.1, 4, [稀疏与边缘推理])
  item(2.55, 5, [与核共享 L1 的加速引擎])
  item(2.0, 6, [专用计算引擎])
})
