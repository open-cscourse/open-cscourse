// 大语言模型离群激活通道下的免微调剪枝机理对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧校准输入与单行权重
  box_node(draw, (0.0, 3.55), (5.00, 6.35),
    [
      #text(weight: "bold", fill: c_orange)[校准激活列范数] \
      #v(2pt)
      #small[常规通道 $norm(X_0)_2 = 1.91$ \ 离群通道 $norm(X_3)_2 = 80.55$]
    ],
    bg: bg_orange, c: c_orange)

  box_node(draw, (0.0, 0.30), (5.00, 3.05),
    [
      #text(weight: "bold", fill: c_grey)[线性层权重行 $W_(i, dot)$] \
      #v(2pt)
      #small[$W_(i, 0) = 0.45, space W_(i, 1) = -0.50$ \ 离群列权重 $W_(i, 3) = 0.18$]
    ],
    bg: bg_grey, c: c_grey)

  // 上分支 纯幅值剪枝
  line((5.00, 2.25), (5.85, 4.75), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (5.85, 3.55), (11.65, 6.35),
    [
      #text(weight: "bold", fill: c_orange)[纯权重幅值准则 $|W_(i j)|$] \
      #v(2pt)
      #small[忽视输入尺度，因 $0.18$ 最小而误删 \ 丢失 $0.18 times 80.55$ 主导输出项]
    ],
    bg: bg_orange, c: c_orange)

  line((11.65, 4.95), (12.35, 4.95), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (12.35, 3.55), (17.55, 6.35),
    [
      #text(weight: "bold", fill: c_orange)[免微调输出失真] \
      #v(2pt)
      #small[重构均方误差达 49.29 \ 文本生成困惑度急剧恶化]
    ],
    bg: bg_orange, c: c_orange)

  // 下分支 Wanda 与 SparseGPT
  line((5.00, 4.45), (5.85, 2.15), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  line((5.00, 1.55), (5.85, 1.55), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (5.85, 0.30), (11.65, 3.05),
    [
      #text(weight: "bold", fill: c_blue)[激活感知与二阶补偿] \
      #v(2pt)
      #small[Wanda 按 $|W_(i j)| norm(X_j)_2$ 保离群列 \ SparseGPT 借共享 $H^(-1)$ 逐列补偿]
    ],
    bg: bg_blue, c: c_blue)

  line((11.65, 1.68), (12.35, 1.68), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (12.35, 0.30), (17.55, 3.05),
    [
      #text(weight: "bold", fill: c_green)[零梯度保持高精度] \
      #v(2pt)
      #small[Wanda 重构误差降至 0.31 \ 单遍前向即可完成百亿裁剪]
    ],
    bg: bg_green, c: c_green)
})
