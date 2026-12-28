// 7.4.3 二维 Winograd F(2x2, 3x3) 快速卷积的四阶段变换域流水线。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 阶段一上：离线卷积核变换
  unit(draw, (0.0, 3.62), (3.55, 5.18),
    tiny[*一甲、离线卷积核变换* \ $3 times 3$ 核 $g -> 4 times 4$ 谱块 $U$ \ $U = G g G^top$ \ 推理部署期一次性完成],
    new: false, w: 0.85pt)

  // 阶段一下：输入分块变换
  unit(draw, (0.0, 1.72), (3.55, 3.32),
    tiny[*一乙、重叠输入块变换* \ 步幅 $2$ 切取 $4 times 4$ 窗口 $d$ \ $V = B^top d B in RR^(4 times 4)$ \ $B^top$ 仅含 $0, plus.minus 1$（纯加减）],
    new: true, w: 0.85pt)

  line((3.58, 4.40), (4.18, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.58, 2.52), (4.18, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))

  // 阶段二：变换域 16 桶批量矩阵乘 / 哈达玛乘加
  unit(draw, (4.22, 1.85), (9.90, 5.05),
    align(center)[#text(fill: accent)[*二、变换域 16 坐标独立批量矩阵乘*] \ #v(2pt)
      #tiny[按 16 个变换坐标 $(xi, nu) in {0, 1, 2, 3}^2$ 拆分并行 \
        $M_(c_"out", tilde(p))^((xi, nu)) = sum_(c_"in") U_(c_"out", c_"in")^((xi, nu)) dot V_(c_"in", tilde(p))^((xi, nu))$ \
        每个 $2 times 2$ 输出块每对通道仅需 *16 次乘法* \
        相比直接卷积 *36 次乘法* 降至 *$4 \/ 9$*（少算 $2.25$ 倍）]],
    new: true, w: 0.95pt)

  line((9.93, 3.45), (10.45, 3.45), stroke: 0.85pt + accent, mark: arrow(accent))

  // 阶段三：输出逆变换
  unit(draw, (10.48, 1.85), (W, 5.05),
    tiny[*三、输出逆变换与拼接* \ $4 times 4$ 乘积块 $M -> 2 times 2$ 块 \ $Y_"tile" = A^top M A in RR^(2 times 2)$ \ $A^top$ 仅含 $0, plus.minus 1$（纯加减） \ 无重叠拼回完整输出特征图],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)

  // 底部工程边界横幅
  unit(draw, (0.0, 0.12), (W, 1.44),
    tiny[*工程适用边界与布局协同*\
      大块如 $F(4 times 4, 3 times 3)$ 虽进一步减少乘法，但范德蒙德插值节点令变换矩阵条件数激增，易放大半精度舍入误差\
      工程实现常配合 7.4.1 的 `NCHWc` 通道分块排布，使单条向量寄存器同时完成 $c$ 个连续通道的加减变换],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)
})
