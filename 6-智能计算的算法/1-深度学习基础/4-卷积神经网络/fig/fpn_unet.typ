// 6.1.4 特征金字塔网络 FPN 与编码器-解码器 U-Net 跨尺度跳跃特征融合示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  content((1.95, 5.15), anchor: "center", [*自底向上特征编码*])
  content((7.42, 5.15), anchor: "center", [*自顶向下解码与融合*])
  content((11.90, 5.15), anchor: "center", [*密集视觉预测头职责*])

  // 左侧自底向上金字塔（分辨率递减、语义增强）
  unit(draw, (0.20, 0.55), (3.70, 1.48),
    tiny[*浅层高分辨特征 $C_2$* \ 边缘纹理精细，语义较弱], bg: grey.lighten(25%), w: 0.8pt)
  line((1.95, 1.48), (1.95, 2.02), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.80, 1.75), anchor: "east", tiny[步幅 $2$])

  unit(draw, (0.45, 2.04), (3.45, 2.96),
    tiny[*中层过渡特征 $C_3$* \ 尺度减半，通道数翻倍], bg: accent.lighten(93%), c: accent, w: 0.8pt)
  line((1.95, 2.96), (1.95, 3.50), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.80, 3.23), anchor: "east", tiny[步幅 $2$])

  unit(draw, (0.65, 3.52), (3.25, 4.45),
    tiny[*深层低分辨特征 $C_4$* \ 类别语义强，空间粗糙], new: true, w: 0.85pt)

  // 横向跳跃连接
  line((3.25, 3.98), (6.15, 3.98), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((4.70, 4.24), anchor: "center", tiny(text(fill: ok_col)[$1 times 1$ 通道对齐]))

  line((3.45, 2.50), (5.44, 2.50), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((4.44, 2.76), anchor: "center", tiny(text(fill: ok_col)[横向跳跃]))

  line((3.70, 1.02), (5.24, 1.02), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((4.46, 1.28), anchor: "center", tiny(text(fill: ok_col)[横向跳跃]))

  // 右中自顶向下恢复路径
  unit(draw, (6.15, 3.52), (8.70, 4.45),
    tiny[*高层融合图 $P_4$* \ 承载大尺度目标语义], new: true, w: 0.85pt)

  line((7.42, 3.52), (7.42, 3.12), stroke: 0.8pt + accent)
  content((7.56, 3.30), anchor: "west", tiny[$2 times$ 上采样])
  circle((5.64, 2.50), radius: 0.18, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((5.64, 2.50), anchor: "center", tiny[*$+$*])
  line((7.42, 3.12), (5.64, 3.12), stroke: 0.8pt + accent)
  line((5.64, 3.12), (5.64, 2.68), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.82, 2.50), (6.05, 2.50), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (6.05, 2.04), (8.80, 2.96),
    tiny[*中层融合图 $P_3$* \ 融合深层语义与轮廓], new: true, w: 0.85pt)

  line((7.42, 2.04), (7.42, 1.64), stroke: 0.8pt + accent)
  content((7.56, 1.82), anchor: "west", tiny[$2 times$ 上采样])
  circle((5.44, 1.02), radius: 0.18, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((5.44, 1.02), anchor: "center", tiny[*$+$*])
  line((7.42, 1.64), (5.44, 1.64), stroke: 0.8pt + accent)
  line((5.44, 1.64), (5.44, 1.20), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.62, 1.02), (5.90, 1.02), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (5.90, 0.55), (8.95, 1.48),
    tiny[*精细融合图 $P_2$* \ 兼具语义与锐利边界], new: true, w: 0.85pt)

  // 最右侧下游任务衔接箭头与说明框
  line((8.70, 3.98), (9.82, 3.98), stroke: 0.75pt + ink, mark: arrow(ink))
  line((8.80, 2.50), (9.82, 2.50), stroke: 0.75pt + ink, mark: arrow(ink))
  line((8.95, 1.02), (9.82, 1.02), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (9.85, 3.45), (13.95, 4.55),
    tiny[*FPN 分层多尺度检测* \ 各层独立挂载检测头，按目标 \ 面积分流大中小尺度物体],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (9.85, 1.96), (13.95, 3.06),
    tiny[*U-Net 跳跃拼接分割* \ 编码与解码同尺度特征沿通道 \ 拼接，逐像素恢复精细掩码],
    bg: white, c: ok_col, w: 0.75pt)

  unit(draw, (9.85, 0.48), (13.95, 1.58),
    tiny[*FCN 全卷积空间映射* \ 以 $1 times 1$ 卷积取代固定全连接 \ 原生兼容任意分辨率图像],
    bg: grey.lighten(35%), c: ink, w: 0.75pt)
})
