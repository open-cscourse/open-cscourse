// 密码学隐私保护机器学习：联邦安全聚合（SecAgg）与 MPC/FHE/TEE 权衡
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.45), (17.6, 7.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((8.8, 6.82), anchor: "center", text(fill: blue)[联邦安全聚合（SecAgg）：成对掩码、求和抵消])

  boxnode(draw, (0.4, 5.15), (5.5, 6.4),
    tiny(text(fill: blue)[客户端 0 掩码向量\ $y_0 = (g_0 + r_(0,1) + r_(0,2)) mod M$]),
    bg: blue_bg, c: blue)
  boxnode(draw, (0.4, 3.7), (5.5, 4.95),
    tiny(text(fill: blue)[客户端 1 掩码向量\ $y_1 = (g_1 - r_(0,1) + r_(1,2)) mod M$]),
    bg: blue_bg, c: blue)

  line((5.5, 5.77), (6.4, 5.2), stroke: 0.9pt + blue, mark: arrow(blue))
  line((5.5, 4.32), (6.4, 4.88), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (6.4, 3.85), (11.6, 6.25),
    tiny(text(fill: orange)[好奇聚合服务器\ 单份 $y_i$ 等价均匀噪声\ 阻断明文梯度反演]),
    bg: orange_bg, c: orange)

  line((11.6, 5.05), (12.4, 5.05), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (12.4, 3.85), (17.2, 6.25),
    tiny(text(fill: green)[模 $M$ 求和还原\ $+r_(i,j)$ 与 $-r_(i,j)$ 相消\ 得精确 $sum g_i mod M$]),
    bg: green_bg, c: green)

  rect((0.0, 0.0), (17.6, 3.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 2.7), anchor: "center", [隐私保护机器学习（PPML）工程权衡])

  boxnode(draw, (0.4, 0.35), (4.4, 2.3),
    tiny(text(fill: blue)[SecAgg 安全聚合\ 掩码轻量护梯度\ 须叠 DP 护权重]),
    bg: blue_bg, c: blue)

  boxnode(draw, (4.7, 0.35), (8.7, 2.3),
    tiny(text(fill: purple)[MPC 多方计算\ 秘密分享联合算\ 通信轮次开销高]),
    bg: purple_bg, c: purple)

  boxnode(draw, (9.0, 0.35), (13.0, 2.3),
    tiny(text(fill: orange)[FHE 全同态加密\ 密文直接算推理\ 算力增 $10^3$–$10^5$ 倍]),
    bg: orange_bg, c: orange)

  boxnode(draw, (13.3, 0.35), (17.2, 2.3),
    tiny(text(fill: green)[GPU TEE 机密计算\ 显存加密 + 证明\ 近原生、信硬件根]),
    bg: green_bg, c: green)
})
