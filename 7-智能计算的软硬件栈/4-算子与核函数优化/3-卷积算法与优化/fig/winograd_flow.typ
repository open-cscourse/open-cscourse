// 7.4.3 二维 Winograd F(2x2, 3x3) 快速卷积的四阶段变换域批量矩阵乘流水线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 阶段一上：离线卷积核变换
  unit(draw, (0, 2.90), (4.35, 4.75),
    tiny[*离线滤波器谱变换* \ $3 times 3$ 核 $g -> 4 times 4$ 块 $U$ \ $U = G g G^top$（部署期预计算）],
    bg: slt_bg, c: slt_s, w: 0.85pt)

  // 阶段一下：在线输入窗口纯加减变换
  unit(draw, (0, 0.55), (4.35, 2.40),
    tiny[*重叠输入块纯加减变换* \ 步幅 $2$ 切 $4 times 4$ 窗口 $d$ \ $V = B^top d B$（仅含 $0, plus.minus 1$）],
    bg: blue_bg, c: blue_s, w: 0.85pt)

  line((4.40, 3.82), (5.20, 3.10), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  line((4.40, 1.48), (5.20, 2.20), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  // 阶段二：变换域 16 桶独立批量矩阵乘
  unit(draw, (5.26, 0.80), (12.10, 4.50),
    align(center)[#small(text(fill: blue_s)[*变换域 16 坐标独立批量矩阵乘*]) \ #v(3pt)
      #tiny[对 $(\xi, \nu) in {0, 1, 2, 3}^2$ 并行执行稠密 GEMM \
        $M_(c_"out", tilde(p))^((xi, nu)) = sum_(c_"in") U_(c_"out", c_"in")^((xi, nu)) dot V_(c_"in", tilde(p))^((xi, nu))$ \
        单块每通道对由 *36 次乘法降至 16 次*（缩至 $4 \/ 9$）]],
    bg: blue_bg, c: blue_s, w: 0.95pt)

  line((12.16, 2.65), (12.92, 2.65), stroke: 0.85pt + grn_s, mark: arrow(grn_s))

  // 阶段三：输出逆变换与拼接
  unit(draw, (12.98, 0.80), (17.50, 4.50),
    tiny[*纯加减输出逆变换* \ $4 times 4$ 块 $M -> 2 times 2$ 输出 \ $Y_"tile" = A^top M A$ \ $A^top$ 仅含 $0, plus.minus 1$ \ 无重叠拼回特征图 $Y$],
    bg: grn_bg, c: grn_s, w: 0.85pt)
})
