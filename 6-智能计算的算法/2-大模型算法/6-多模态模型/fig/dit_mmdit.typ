// 6.2.6 扩散 Transformer (DiT) 的 adaLN-Zero 调制块与 MMDiT 双流联合注意力图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半框 (0..6.85) DiT adaLN-Zero 残差块
  rect((0, 0.10), (6.85, 5.65), radius: 0.12, stroke: 0.7pt + ink.lighten(45%), fill: grey.lighten(60%))
  content((3.42, 5.36), anchor: "center", small(text(fill: accent)[*（a）DiT 零初始化自适应层归一化块*]))

  // 条件分支 (高 1.24 cm, 3 行字充裕)
  unit(draw, (0.25, 3.74), (2.58, 4.98),
    align(center)[*时间步与条件*\
      #tiny[零初值线性层]\
      #tiny[回归 $(tilde(gamma), beta, alpha)$]],
    bg: warn.lighten(92%), c: warn)

  // 主干输入
  unit(draw, (2.88, 4.32), (6.15, 4.98),
    align(center)[#tiny[输入潜空间块词元 $h$]],
    bg: white)

  // 残差旁路 (右侧竖线 x=6.45, 远离中间框 x<=5.88)
  line((6.15, 4.65), (6.48, 4.65), stroke: 0.75pt + ink)
  line((6.48, 4.65), (6.48, 0.88), stroke: 0.75pt + ink)
  line((6.48, 0.88), (5.75, 0.88), stroke: 0.75pt + ink, mark: arrow(ink))
  content((6.42, 2.75), anchor: "east", align(right, tiny[恒等\ 旁路]))

  line((4.40, 4.32), (4.40, 3.82), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (2.88, 2.94), (5.82, 3.80),
    align(center)[#tiny[无参数归一化与仿射调制]\
      #tiny[$(1 + tilde(gamma)) dot.o "LN"(h) + beta$]],
    new: true)

  line((2.58, 4.25), (2.88, 3.42), stroke: 0.75pt + warn, mark: arrow(warn))
  line((4.35, 2.94), (4.35, 2.52), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (2.88, 1.80), (5.82, 2.50),
    align(center)[#tiny[自注意力或前馈子层 $f(dot)$]],
    bg: white)

  line((4.35, 1.80), (4.35, 1.38), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (2.88, 0.38), (5.75, 1.36),
    align(center)[#tiny[门控缩放加残差]\
      #tiny[$h' = h + alpha dot.o f(dot)$]],
    bg: okcol.lighten(90%), c: okcol)

  // α 连线
  line((1.35, 3.74), (1.35, 0.88), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  line((1.35, 0.88), (2.88, 0.88), stroke: 0.75pt + warn, mark: arrow(warn))
  content((2.10, 1.15), anchor: "center", tiny(text(fill: warn)[初值 $alpha = 0$]))

  // 右半框 (7.15..14.20) MMDiT 双流图文联合自注意力
  rect((7.15, 0.10), (14.20, 5.65), radius: 0.12, stroke: 0.7pt + ink.lighten(45%), fill: grey.lighten(60%))
  content((10.67, 5.36), anchor: "center", small(text(fill: accent)[*（b）MMDiT 双流图文联合注意力*]))

  // 左支 文本流 / 右支 图像视频潜空间流
  unit(draw, (7.40, 4.00), (10.50, 4.98),
    align(center)[*文本条件词元流*\
      #tiny[专属调制与 $Q_t, K_t, V_t$]],
    bg: white)

  unit(draw, (10.85, 4.00), (13.95, 4.98),
    align(center)[*图像视频潜空间流*\
      #tiny[专属调制与 $Q_z, K_z, V_z$]],
    new: true)

  line((8.95, 4.00), (9.85, 3.42), stroke: 0.8pt + ink, mark: arrow(ink))
  line((12.40, 4.00), (11.50, 3.42), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 2.14), (13.85, 3.40),
    align(center)[*序列维拼接双向联合自注意力*\
      #tiny[拼接 $[Q_t ; Q_z]$、$[K_t ; K_z]$、$[V_t ; V_z]$ 同层交互]\
      #tiny[文本与视觉区域在同一注意力矩阵内双向对齐]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((9.85, 2.14), (8.95, 1.54), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.50, 2.14), (12.40, 1.54), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.40, 0.38), (10.50, 1.52),
    align(center)[*文本专属门控前馈*\
      #tiny[拆回文本序列独立更新]],
    bg: white)

  unit(draw, (10.85, 0.38), (13.95, 1.52),
    align(center)[*视觉专属门控前馈*\
      #tiny[拆回潜空间块独立更新]],
    new: true)
})
