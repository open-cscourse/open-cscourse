// 训练数据隐私攻击：成员推理损失分布分离与黑盒数据提取
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：成员推理攻击（MIA）损失分布分离
  rect((0.0, 0.0), (8.6, 6.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.3, 6.38), anchor: "center", [成员推理攻击（MIA）：损失分布分离])

  // 坐标轴
  line((0.9, 1.5), (8.0, 1.5), stroke: 0.85pt + ink, mark: arrow(ink))
  line((0.9, 1.5), (0.9, 5.4), stroke: 0.85pt + ink, mark: arrow(ink))
  content((7.5, 1.15), anchor: "center", tiny[损失 $ell(x, y; theta)$])
  content((1.65, 5.45), anchor: "center", tiny[概率密度])

  // 成员样本分布曲线（低损失高尖峰）
  bezier((1.1, 1.52), (3.6, 1.52), (1.7, 5.5), (2.7, 5.5), stroke: 1.2pt + redc)
  content((2.2, 4.95), anchor: "center", tiny(text(fill: redc)[训练成员]))

  // 非成员样本分布曲线（右移高损失）
  bezier((2.8, 1.52), (7.6, 1.52), (4.6, 4.6), (6.1, 4.6), stroke: 1.2pt + blue)
  content((5.85, 4.42), anchor: "center", tiny(text(fill: blue)[未见非成员]))

  // 判别阈值 tau
  line((3.3, 1.5), (3.3, 4.85), stroke: (paint: orange, thickness: 0.9pt, dash: "dashed"))
  content((3.3, 5.15), anchor: "center", tiny(text(fill: orange)[阈值 $tau$]))

  boxnode(draw, (0.6, 0.25), (8.0, 0.95),
    tiny(text(fill: ink)[$ell <= tau$ 判为成员；优势度 $"Adv"_"MIA" = "TPR" - "FPR"$]),
    bg: white, c: slate)

  // 右面板：黑盒训练数据提取（与明文梯度反演对照）
  rect((9.0, 0.0), (17.6, 6.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.3, 6.38), anchor: "center", [训练数据提取与梯度反演路径])

  boxnode(draw, (9.5, 4.4), (13.1, 5.85),
    small(text(fill: blue)[常见短前缀采样\ 多样性批量续写]),
    bg: blue_bg, c: blue)
  line((13.1, 5.12), (13.8, 5.12), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (13.8, 4.4), (17.1, 5.85),
    small(text(fill: orange)[困惑度比值排序\ 筛出高熵背诵串]),
    bg: orange_bg, c: orange)

  line((15.45, 4.4), (15.45, 3.7), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (9.5, 2.2), (17.1, 3.7),
    small(text(fill: redc)[逐字提取真实隐私（姓名、密钥、代码）\ 模型越大、重复越多，提取概率超线性上升]),
    bg: red_bg, c: redc)

  boxnode(draw, (9.5, 0.35), (17.1, 1.85),
    small(text(fill: purple)[协作训练明文梯度反演（DLG）\ 最小化 $norm(nabla_theta cal(L)(hat(x), hat(y)) - g_"true")_2^2$ 重构原样本]),
    bg: purple_bg, c: purple)
})
