// TPU 片上 ICI 直连三维环面拓扑（左）与机架间 MEMS 光路交换（OCS）故障绕行示意（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：三维环面局部 2x2x2 拓扑 + 环面绕回弧线
  content((2.65, 4.2), small[*片上 ICI 直连三维环面（无中心交换机）*])
  let nodes = (
    (0.55, 2.45, [T0]), (2.75, 2.45, [T1]),
    (0.55, 0.85, [T2]), (2.75, 0.85, [T3]),
    (1.55, 3.15, [T4]), (3.75, 3.15, [T5]),
    (1.55, 1.55, [T6]), (3.75, 1.55, [T7]),
  )
  // 绕回环面虚弧线（示意 Torus 首尾相连）
  bezier((0.9, 2.95), (3.1, 2.95), (1.6, 3.85), (2.4, 3.85), stroke: (paint: c_comp, thickness: 0.7pt, dash: "dashed"))
  bezier((0.55, 2.7), (0.55, 1.1), (-0.15, 2.2), (-0.15, 1.6), stroke: (paint: c_comp, thickness: 0.7pt, dash: "dashed"))
  for (a, b) in ((0,1),(2,3),(0,2),(1,3),(4,5),(6,7),(4,6),(5,7),(0,4),(1,5),(2,6),(3,7)) {
    let pa = nodes.at(a)
    let pb = nodes.at(b)
    line((pa.at(0) + 0.35, pa.at(1) + 0.25), (pb.at(0) + 0.35, pb.at(1) + 0.25), stroke: 0.85pt + c_inter)
  }
  for (x, y, lbl) in nodes {
    box_role(draw, (x, y), (x + 0.7, y + 0.5), tiny[*#lbl*], role: c_comp, w: 0.75pt)
  }
  content((2.35, 0.3), tiny[每片自带 6 方向路由器，首尾绕回构成三维环面])

  line((5.2, 0.2), (5.2, 4.3), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：机架间全光 OCS 动态切分与故障绕行
  let rx = 5.65
  content((rx + 3.45, 4.2), small[*机架间 MEMS 光路交换（4096 芯片 Pod）*])
  let racks = (
    (0.0,  [机架 0], [4×4×4], c_mem,  false),
    (1.85, [机架 1], [4×4×4], c_mem,  false),
    (3.7,  [故障机架], [已隔离], c_ctrl, true),
    (5.55, [机架 3], [4×4×4], c_mem,  false),
  )
  for (dx, t1, t2, col, bad) in racks {
    box_role(draw, (rx + dx, 2.75), (rx + dx + 1.45, 3.65), align(center)[#tiny[*#t1*] \ #tiny(t2)], role: col, dashed: bad)
    if not bad {
      line((rx + dx + 0.72, 2.75), (rx + 3.5, 1.8), stroke: 0.95pt + c_dma)
    } else {
      line((rx + dx + 0.72, 2.75), (rx + 3.5, 1.8), stroke: (paint: luma(185), thickness: 0.7pt, dash: "dotted"))
    }
  }
  box_role(draw, (rx + 0.5, 1.0), (rx + 6.5, 1.8), align(center)[#small[*全光 MEMS 光路交换机（OCS）*] \ #tiny[微镜反射直切光路，无光电转换]], role: c_ctrl, w: 0.85pt)
  content((rx + 3.5, 0.35), tiny[按作业形状动态重组环面切片，绕开故障机架不停服])
})
