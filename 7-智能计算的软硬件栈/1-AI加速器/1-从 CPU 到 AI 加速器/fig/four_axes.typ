// 从第 3 章通用 CPU 过渡到 AI 加速器的四维统一抽象与统一角色色板。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.3, 4.35), small[*通用 CPU（单线程低延迟）*])
  content((9.7, 4.35), small[*AI 加速器（张量高吞吐统一抽象）*])

  let dims = (
    (3.3, c_comp, [标量 ALU 与窄 SIMD], [计算粒度与精度], [二维/三维矩阵单元 + 低精度]),
    (2.2, c_ctrl, [分支预测与动态乱序], [控制权归属], [海量线程束切换 或 静态/显式排程]),
    (1.1, c_mem,  [硬件透明多级缓存], [片上存储组织], [显式便笺存储 + 异步搬运引擎]),
    (0.0, c_inter,[多核缓存一致性总线], [片间互连扩展], [高速张量互连与机架级超节点]),
  )
  for (y, role, left_t, mid_t, right_t) in dims {
    box_role(draw, (0.0, y), (4.6, y + 0.78), small(left_t), role: c_inter, dashed: true)
    line((4.7, y + 0.39), (7.1, y + 0.39), stroke: 1.0pt + role, mark: arrow(role))
    content((5.9, y + 0.62), tiny(text(fill: role)[*#mid_t*]))
    box_role(draw, (7.2, y), (12.4, y + 0.78), small(right_t), role: role)
  }

  // 底部统一图例（标明 7.1 全节共享角色色系）
  let lg = (
    (0.0, c_comp, [计算单元]),
    (2.5, c_ctrl, [控制与调度]),
    (5.2, c_mem,  [片上存储]),
    (7.7, c_dma,  [异步搬运]),
    (10.2, c_inter,[片外与互连]),
  )
  for (x, col, t) in lg {
    rect((x, -0.78), (x + 0.42, -0.46), fill: col.lighten(80%), stroke: 0.8pt + col)
    content((x + 0.55, -0.62), anchor: "west", tiny(t))
  }
})
