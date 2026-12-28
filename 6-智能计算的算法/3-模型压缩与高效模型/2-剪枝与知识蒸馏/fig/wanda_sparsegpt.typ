// 大模型含离群激活通道下的 Wanda 与 SparseGPT 免微调剪枝机理对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm

  // 左侧校准输入与权重张量
  unit(draw, (0.0, 3.15), (3.85, 5.30),
    align(center)[*校准激活 $X in RR^(N times d_"in")$*\
      #v(2pt)
      #tiny[常规通道 $norm(X_0)_2 = 1.9$ \ 常规通道 $norm(X_1)_2 = 2.0$ \ #text(fill: warn)[*离群通道 $norm(X_3)_2 = 80.5$*]]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  unit(draw, (0.0, 0.45), (3.85, 2.65),
    align(center)[*线性层权重行 $W_(i, dot)$*\
      #v(2pt)
      #tiny[$W_(i, 0) = 0.45, space W_(i, 1) = -0.50$ \ $W_(i, 2) = 0.35, space$ #text(fill: accent)[*$W_(i, 3) = 0.18$*] \ 列 3 权重小但乘激活贡献最大]],
    new: false, w: 0.85pt)

  // 上分支 纯权重幅值剪枝
  line((3.85, 2.10), (4.55, 4.35), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (4.55, 3.45), (9.10, 5.30),
    align(center)[#text(fill: warn)[*纯权重幅值准则 $S_(i j) = |W_(i j)|$*]\
      #v(2pt)
      #tiny[仅观察静态权重，忽视输入激活尺度 \ 因 $|W_(i, 3)| = 0.18$ 最小而将该列置零 \ 丢失 $0.18 times 80.5$ 的核心输出分量]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  line((9.10, 4.38), (9.70, 4.38), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (9.70, 3.45), (14.10, 5.30),
    align(center)[#text(fill: warn)[*免微调输出严重失真*]\
      #v(2pt)
      #tiny[层重构误差 $norm(Y - hat(Y))_F^2$ 激增百倍 \ 大模型难承全量重训恢复开销 \ 语言建模困惑度急剧恶化]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  // 下分支 Wanda 与 SparseGPT
  line((3.85, 4.00), (4.55, 1.95), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.85, 1.55), (4.55, 1.55), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (4.55, 0.45), (9.10, 2.85),
    align(center)[#text(fill: accent)[*激活感知免重训一次性剪枝*]\
      #v(2pt)
      #tiny[*Wanda* 按 $|W_(i j)| dot norm(X_j)_2$ 逐行打分 \ 离群列得分 $14.5$ 居首而被完整保留 \ *SparseGPT* 借 $H = X^top X + lambda I$ 二阶补偿]],
    new: true, w: 0.9pt)

  line((9.10, 1.65), (9.70, 1.65), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  unit(draw, (9.70, 0.45), (14.10, 2.85),
    align(center)[#text(fill: ok_col)[*零梯度回传保持高精度*]\
      #v(2pt)
      #tiny[无需反向传播或权重微调训练 \ 百亿模型单遍前向即可完成裁剪 \ 50% 或 2 比 4 稀疏下保持低困惑度]],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.85pt)
})
