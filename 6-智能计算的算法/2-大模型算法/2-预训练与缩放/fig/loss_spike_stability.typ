// 大规模混合精度预训练损失尖峰成因与 QK-Norm、z-loss 协同稳定机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 损失尖峰轨迹与诱因
  rect((0, 0.55), (5.65, 5.85), radius: 0.12, stroke: 0.85pt + ink, fill: white)
  content((2.82, 5.50), anchor: "center", small[*混合精度训练损失尖峰现象*])

  let ox = 0.85
  let oy = 2.48
  line((ox, oy), (5.30, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.02), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.08, 2.15), anchor: "center", tiny[训练迭代步数])
  content((ox - 0.10, 4.82), anchor: "east", tiny[损失])

  line((0.95, 4.58), (1.75, 3.68), (2.45, 3.32), (2.72, 4.90), (2.98, 4.28), (3.45, 4.42), (4.35, 4.35),
    stroke: (paint: warn, thickness: 1.05pt, dash: "dashed"))
  content((3.72, 4.80), anchor: "center", tiny(text(fill: warn)[*损失尖峰与崩溃*]))

  line((0.95, 4.58), (1.75, 3.68), (2.55, 3.28), (3.45, 3.00), (4.35, 2.82), (5.15, 2.70),
    stroke: 1.2pt + accent)
  content((4.15, 3.18), anchor: "center", tiny(text(fill: accent)[稳定收敛轨迹]))

  unit(draw, (0.26, 0.76), (5.39, 1.92),
    tiny[*两类核心微观失稳诱因*\ 注意力查询与键向量范数膨胀致梯度震荡\ 词表输出对数几率整体漂移致配分函数上溢],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  // 右栏 算法级稳定防护链路
  let dx = 5.98
  rect((dx, 0.55), (W, 5.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(97%))
  content((dx + 4.11, 5.50), anchor: "center", small(text(fill: accent)[*面向千亿级预训练的算法级数值稳定配方*]))

  unit(draw, (dx + 0.28, 3.98), (dx + 2.58, 5.08),
    tiny[*Q / K 线性投影*\ 权重增幅放大\ 原始内积失控],
    bg: white, c: ink, w: 0.75pt)
  line((dx + 2.62, 4.53), (dx + 2.98, 4.53), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (dx + 3.02, 3.98), (dx + 5.52, 5.08),
    tiny[*均方根 QK-Norm*\ 逐头归一化 $q, k$\ 内积严格有界],
    new: true, w: 0.85pt)
  line((dx + 5.56, 4.53), (dx + 5.92, 4.53), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (dx + 5.96, 3.98), (W - 0.28, 5.08),
    tiny[*稳定注意力分布*\ 避免单点饱和\ 雅可比梯度平滑],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)

  unit(draw, (dx + 0.28, 2.50), (dx + 2.58, 3.65),
    tiny[*输出对数几率 $z$*\ 整体平移不变性\ 易向大数值漂移],
    bg: white, c: ink, w: 0.75pt)
  line((dx + 2.62, 3.08), (dx + 2.98, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (dx + 3.02, 2.50), (dx + 5.52, 3.65),
    tiny[*`z-loss` 正则项*\ $+ lambda_z (log sum_v e^(z_v))^2$\ 概率分布排序不变],
    new: true, w: 0.85pt)
  line((dx + 5.56, 3.08), (dx + 5.92, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (dx + 5.96, 2.50), (W - 0.28, 3.65),
    tiny[*锚定配分函数*\ 将 $log Z$ 拉回 $0$\ 杜绝半精度溢出],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)

  unit(draw, (dx + 0.28, 0.76), (W - 0.28, 2.18),
    tiny[*深度缩放初始化与优化器协同防线*\ 残差分支输出层按 $1 / sqrt(2 L)$ 缩放初始方差，配合单精度主权重累加、\ AdamW 解耦权重衰减与全局梯度裁剪（阈值 $1.0$）拦截异常梯度],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[QK-Norm 与 z-loss 分别封堵注意力层和输出层的对数几率发散通道，从源头消除混合精度损失尖峰])
})
