// 从第 3 章通用 CPU 过渡到 AI 加速器的四维统一抽象及 7.1 全节统一色板。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.35, 4.45), small[*通用 CPU（单线程低延迟）*])
  content((9.9, 4.45), small[*AI 加速器（张量高吞吐统一抽象）*])

  let dims = (
    (3.35, c_comp,  [标量 ALU 与窄 SIMD 向量],     [1. 计算粒度与精度], [二维/三维矩阵单元 + BF16/FP8 低精度]),
    (2.25, c_ctrl,  [分支预测与动态乱序执行],       [2. 控制权归属],     [海量线程束切换 或 编译静态/显式排程]),
    (1.15, c_mem,   [硬件透明多级缓存（L1/L2/L3）], [3. 片上存储与数据流], [显式便笺存储 + 异步搬运引擎]),
    (0.05, c_inter, [多核缓存一致性总线],           [4. 片间互连扩展],   [高速张量互连与机架级超节点]),
  )
  for (y, role, left_t, mid_t, right_t) in dims {
    box_role(draw, (0.0, y), (4.7, y + 0.78), small(left_t), role: c_inter, dashed: true)
    line((4.8, y + 0.39), (7.2, y + 0.39), stroke: 1.1pt + role, mark: arrow(role))
    content((6.0, y + 0.63), tiny(text(fill: role)[*#mid_t*]))
    box_role(draw, (7.3, y), (12.5, y + 0.78), small(right_t), role: role)
  }

  let lg = (
    (0.0, c_comp,  [计算单元]),
    (2.5, c_ctrl,  [控制与调度]),
    (5.2, c_mem,   [片上存储]),
    (7.7, c_dma,   [异步搬运]),
    (10.2, c_inter,[片外与互连]),
  )
  for (x, col, t) in lg {
    rect((x, -0.78), (x + 0.42, -0.46), fill: col.lighten(80%), stroke: 0.8pt + col)
    content((x + 0.56, -0.62), anchor: "west", tiny(t))
  }
})
