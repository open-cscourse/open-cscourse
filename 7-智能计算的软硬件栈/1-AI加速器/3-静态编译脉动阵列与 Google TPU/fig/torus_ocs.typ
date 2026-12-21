// TPU Pod 无中心交换机三维环面（3D Torus）直连拓扑与机架间光路交换（OCS）动态重构。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：3D Torus 局部网格（2x2 前后两层示意）
  content((2.6, 4.0), small[*片上 ICI 直连三维环面（无中心交换机）*])
  let nodes = (
    (0.6, 2.5, [T0]), (2.6, 2.5, [T1]),
    (0.6, 0.9, [T2]), (2.6, 0.9, [T3]),
    (1.6, 3.1, [T4]), (3.6, 3.1, [T5]),
    (1.6, 1.5, [T6]), (3.6, 1.5, [T7]),
  )
  // 边：后层、前层与纵深连线
  for (a, b) in ((0,1),(2,3),(0,2),(1,3),(4,5),(6,7),(4,6),(5,7),(0,4),(1,5),(2,6),(3,7)) {
    let pa = nodes.at(a)
    let pb = nodes.at(b)
    line((pa.at(0) + 0.35, pa.at(1) + 0.25), (pb.at(0) + 0.35, pb.at(1) + 0.25), stroke: 0.8pt + c_inter)
  }
  for (x, y, lbl) in nodes {
    box_role(draw, (x, y), (x + 0.7, y + 0.5), tiny(lbl), role: c_comp, w: 0.7pt)
  }
  content((2.4, 0.3), tiny[每片自带 6 方向路由器，环形绕回连成三维环面])

  // 右侧：光路交换（OCS）跨机柜动态切分
  let rx = 6.2
  content((rx + 2.9, 4.0), small[*机架间光路交换（OCS）与 4096 芯片 Pod*])
  for i in range(3) {
    let x = rx + i * 2.0
    box_role(draw, (x, 2.6), (x + 1.65, 3.45), align(center)[#tiny[*机架 #i*] \ #tiny[4×4×4 芯片块]], role: c_mem, w: 0.7pt)
    line((x + 0.82, 2.6), (rx + 2.82, 1.75), stroke: 0.9pt + c_dma)
  }
  box_role(draw, (rx + 0.6, 1.05), (rx + 5.1, 1.75), small[*MEMS 光路交换机（OCS，全光无光电转换）*], role: c_ctrl)
  content((rx + 2.85, 0.45), tiny[按作业形状动态重配拓扑，并直接绕开故障机架])
})
