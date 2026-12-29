// 7.4.3 低比特 INT8 仿射量化微内核中的位宽拓宽瓶颈与离线权重行和零点抵消对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上通道：朴素内层减零点导致 16 位拓宽
  rect((0, 3.10), (17.50, 5.65), radius: 0.14, fill: slt_bg, stroke: 0.8pt + org_s)
  content((8.75, 5.20), anchor: "center", small(text(fill: org_s)[*朴素内层先减零点 $sum (q_x - z_x)(q_w - z_w)$ 被迫拓宽至 16 位*]))

  unit(draw, (0.40, 3.48), (5.25, 4.65),
    tiny[8 位激活 $q_x$ 与权重 $q_w$],
    bg: white, c: slt_s, w: 0.75pt)

  line((5.32, 4.06), (6.08, 4.06), stroke: 0.85pt + org_s, mark: arrow(org_s))

  unit(draw, (6.15, 3.48), (11.75, 4.65),
    tiny[*减 $z_x, z_w$ 拓宽为 INT16* \ 寄存器并行通道数减半],
    bg: org_bg, c: org_s, w: 0.8pt)

  line((11.82, 4.06), (12.58, 4.06), stroke: 0.85pt + org_s, mark: arrow(org_s))

  unit(draw, (12.65, 3.48), (17.10, 4.65),
    tiny[阻塞 8 位字节内积指令 \ 整数算力损失过半],
    bg: org_bg, c: org_s, w: 0.8pt)

  // 下通道：代数展开离线权重行和折叠进 INT32 偏置
  rect((0, 0), (17.50, 2.75), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((8.75, 2.32), anchor: "center", small(text(fill: blue_s)[*离线权重行和零点抵消（对称权重 $z_w = 0$ 时消除在线补偿项）*]))

  unit(draw, (0.40, 0.45), (5.85, 1.78),
    tiny[*纯 8 位字节流内积* \ 驱动 `SDOT` / `VPDPBUSD` \ 全速累加 $sum q_x q_w$（INT32）],
    bg: blue_bg, c: blue_s, w: 0.85pt)

  content((6.25, 1.11), anchor: "center", small[$+$])

  unit(draw, (6.65, 0.45), (12.55, 1.78),
    tiny[*离线预计算 INT32 有效偏置* \ $b'_(c_"out") = b_(c_"out") - z_x sum q_w + K z_x z_w$ \ 部署期折叠，运行期零开销],
    bg: grn_bg, c: grn_s, w: 0.85pt)

  line((12.62, 1.11), (13.35, 1.11), stroke: 0.85pt + grn_s, mark: arrow(grn_s))

  unit(draw, (13.42, 0.45), (17.10, 1.78),
    tiny[*定点缩放截断写回* \ 逐比特精确等价],
    bg: grn_bg, c: grn_s, w: 0.8pt)
})
