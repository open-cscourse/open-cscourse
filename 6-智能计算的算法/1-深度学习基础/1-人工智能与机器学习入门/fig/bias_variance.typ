// 6.1.1 模型容量对训练与测试误差曲线、偏差方差权衡及数据三集隔离图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧误差曲线坐标区 0 .. 7.85
  rect((0, 0.10), (7.85, 5.55), radius: 0.10, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((3.925, 5.22), anchor: "center", [*模型容量与偏差—方差权衡曲线*])

  let ox = 0.85
  let oy = 0.85
  line((ox, oy), (7.45, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 4.80), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.15, 0.38), anchor: "center", tiny[模型有效容量（多项式阶数 $M$ 或自由参数规模）])
  content((0.40, 2.85), anchor: "center", angle: 90deg, tiny[均方预测误差])

  // 最优容量竖虚线 x = 4.00
  line((4.00, oy), (4.00, 4.58), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"))
  content((4.00, 4.70), anchor: "south", tiny(text(fill: okc)[*最优有效容量*]))

  // 训练误差单调下降曲线
  let tr_pts = (
    (1.15, 3.85), (2.00, 2.75), (2.95, 1.95), (4.00, 1.48),
    (5.15, 1.18), (6.20, 1.00), (7.15, 0.92)
  )
  catmull(..tr_pts, stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((5.35, 1.48), anchor: "center", tiny(text(fill: accent)[*训练误差 $hat(R)_"train"$*]))

  // 期望测试误差 U 形曲线
  let te_pts = (
    (1.15, 4.18), (2.05, 3.12), (3.05, 2.38), (4.00, 2.08),
    (5.05, 2.36), (6.10, 3.15), (7.15, 4.35)
  )
  catmull(..te_pts, stroke: 1.2pt + warn)
  circle((4.00, 2.08), radius: 0.065, fill: okc, stroke: none)
  content((4.90, 3.32), anchor: "center", tiny(text(fill: warn)[*期望测试误差 $R_"test"$*]))

  // 泛化间隔双箭头 x = 6.80
  line((6.80, 1.00), (6.80, 3.88), stroke: 0.75pt + ink,
    mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.6))
  content((6.70, 2.42), anchor: "east", tiny[泛化间隔])

  content((2.35, 4.32), anchor: "center", tiny(text(fill: ink)[*欠拟合区*\ 高偏差、低方差]))
  content((5.95, 4.42), anchor: "center", tiny(text(fill: warn)[*过拟合区*\ 低偏差、高方差]))

  // 右侧分解与三集划分面板 8.20 .. 14.15
  unit(draw, (8.20, 3.15), (14.15, 5.55),
    align(center)[*期望测试误差的偏差方差分解*\ #v(2pt)
      #tiny[$E[(y - hat(f)_D (x))^2] = "Bias"^2 + "Var" + sigma^2$ \
      偏差 $(E[hat(f)_D (x)] - f^star (x))^2$ 度量拟合不足 \
      方差 $E[(hat(f)_D (x) - overline(f)(x))^2]$ 度量样本敏感度 \
      不可约噪声 $sigma^2$ 源自观测随机扰动下界]],
    new: true, w: 0.85pt)

  unit(draw, (8.20, 0.10), (14.15, 2.85),
    align(center)[*数据集三集隔离与交叉验证准则*\ #v(2pt)
      #tiny[*训练集*用于梯度下降求解模型参数 $theta$ \
      *验证集*（或 $K$ 折轮换）遴选阶数 $M$ 与正则 $lambda$ \
      *测试集*严禁参与调参，仅作最终单次盲测评估 \
      防止超参数迎合测试噪声而造成乐观评估偏倚]],
    bg: okc.lighten(92%), c: okc, w: 0.85pt)
})
