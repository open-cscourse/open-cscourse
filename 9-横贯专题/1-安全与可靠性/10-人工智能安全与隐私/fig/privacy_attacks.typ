// 模型记忆隐私泄露三类核心攻击机理 成员推理、训练数据提取与明文梯度反演。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半区 0..6.75 成员推理损失分布分离与训练数据提取
  rect((0, 0), (6.75, 7.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.375, 6.84), anchor: "center", text(fill: accent)[*成员推理攻击（MIA）与训练数据逐字提取*])

  // 绘制交叉熵损失分布分离示意坐标系
  rect((0.28, 3.15), (6.47, 6.45), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(30%))
  line((0.68, 3.65), (6.15, 3.65), stroke: 0.75pt + ink, mark: arrow(ink))
  line((0.68, 3.65), (0.68, 6.15), stroke: 0.75pt + ink, mark: arrow(ink))
  content((3.45, 3.36), anchor: "center", tiny[样本在目标模型上的交叉熵损失 $ell(x, y; theta)$])
  content((0.78, 6.08), anchor: "west", tiny[密度])

  // 训练集成员低损失峰值曲线
  bezier((0.85, 3.65), (2.00, 5.65), (1.30, 3.75), (1.65, 5.65), stroke: 1.15pt + warn)
  bezier((2.00, 5.65), (3.40, 3.65), (2.35, 5.65), (2.85, 3.75), stroke: 1.15pt + warn)
  content((2.02, 5.92), anchor: "center", tiny(text(fill: warn)[*训练成员分布*]))

  // 未见过非成员高损失峰值曲线
  bezier((2.35, 3.65), (4.20, 5.20), (3.10, 3.75), (3.75, 5.20), stroke: 1.15pt + accent)
  bezier((4.20, 5.20), (5.90, 3.65), (4.65, 5.20), (5.30, 3.75), stroke: 1.15pt + accent)
  content((4.45, 5.48), anchor: "center", tiny(text(fill: accent)[*未见同分布样本*]))

  // 判定阈值线 tau
  line((3.02, 3.65), (3.02, 5.85), stroke: (paint: purple, thickness: 0.9pt, dash: "dashed"))
  content((3.08, 4.75), anchor: "west", tiny(text(fill: purple)[*阈值 $tau$*]))

  unit(draw, (0.28, 0.25), (6.47, 2.90),
    align(center)[#small[*从损失判别到前缀诱导隐私提取*]\
      #tiny[(1) 成员推理依据 $ell(x, y; theta) <= tau$ 判定特定病历是否曾参与训练\ (2) 数据提取输入常见前缀批量采样，借目标模型与参考模型困惑度比值筛出逐字背诵的电话、密钥与私密语料（重复语料加剧背诵）]],
    bg: warn.lighten(92%), c: warn)

  // 右半区 7.15..14.00 分布式/联邦训练明文梯度反演重构攻击
  rect((7.15, 0), (14.00, 7.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.575, 6.84), anchor: "center", text(fill: warn)[*分布式训练明文梯度反演重构攻击（DLG）*])

  unit(draw, (7.38, 5.05), (10.35, 6.45),
    align(center)[#small[*本地私密样本*]\
      #tiny[影像或对话 $(x_"priv", y_"priv")$\ 原始数据未离开本地]],
    bg: safe.lighten(90%), c: safe)

  unit(draw, (10.75, 5.05), (13.77, 6.45),
    align(center)[#small[*上传明文梯度*]\
      #tiny[$g_"true" = nabla_theta cal(L)(x_"priv", y_"priv"; theta)$\ 误以为仅传梯度即安全]],
    bg: gold.lighten(88%), c: gold)

  line((10.35, 5.75), (10.75, 5.75), stroke: 0.85pt + ink, mark: arrow(ink))
  line((12.26, 5.05), (12.26, 4.42), stroke: 0.85pt + warn, mark: arrow(warn))
  content((12.10, 4.74), anchor: "east", tiny(text(fill: warn)[好奇服务器截获 $g_"true"$]))

  unit(draw, (7.38, 2.35), (13.77, 4.40),
    align(center)[#small[*服务器侧虚拟输入梯度匹配反演循环*]\
      #tiny[初始化虚拟输入 $(hat(x)_0, hat(y)_0)$，计算虚拟梯度 $hat(g) = nabla_theta cal(L)(hat(x), hat(y); theta)$\ 最小化距离 $cal(J)(hat(x), hat(y)) = norm(hat(g) - g_"true")_2^2$，对输入 $hat(x)$ 求二阶导迭代更新]],
    bg: white, c: warn, w: 0.9pt)

  line((10.575, 2.35), (10.575, 1.78), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.38, 0.25), (13.77, 1.76),
    align(center)[#small(text(fill: warn)[*像素级与词元级私密原样重构*])\
      #tiny[数百步优化后 $hat(x)^* -> x_"priv"$，证明“数据不出本地、明文上传单端梯度”绝无隐私保证]],
    bg: warn.lighten(88%), c: warn, w: 0.9pt)
})
