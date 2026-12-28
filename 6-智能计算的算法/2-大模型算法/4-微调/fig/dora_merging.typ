// 6.2.4 DoRA 幅度方向解耦与 TIES-Merging 参数空间去符号冲突模型合并示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板 DoRA 幅度与方向显式解耦（0 .. 6.76 cm）
  rect((0, 0.06), (6.76, 6.42), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(97%))
  content((3.38, 6.08), anchor: "center", text(fill: accent)[*DoRA 权重幅度与方向显式解耦*])

  unit(draw, (0.24, 4.30), (3.16, 5.68),
    tiny[*可训幅度向量 $m$*\ 形状 $d_"out" times 1$\ 初始 $m = ||W_0||_c$\ 独立调节各通道模长],
    bg: ok_c.lighten(90%), c: ok_c, w: 0.85pt)

  unit(draw, (3.40, 4.30), (6.52, 5.68),
    tiny[*低秩方向矩阵 $V$*\ $V = W_0 + (alpha / r) B A$\ 冻结 $W_0$，微调 $(B, A)$\ 专司旋转单位方向],
    new: true, w: 0.85pt)

  unit(draw, (3.40, 2.98), (6.52, 3.86),
    tiny[*逐通道二范数归一化*\ $hat(V) = V \/ ||V||_c$（单位向量）],
    bg: white, c: accent, w: 0.8pt)
  line((4.96, 4.30), (4.96, 3.86), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.42, 1.66), (6.34, 2.56),
    tiny[*解耦合成权重* $W' = m dot.o ((W_0 + (alpha / r) B A) / (||W_0 + (alpha / r) B A||_c))$],
    bg: white, c: ok_c, w: 0.85pt)
  line((1.70, 4.30), (2.35, 2.56), stroke: 0.8pt + ok_c, mark: arrow(ok_c))
  line((4.96, 2.98), (4.35, 2.56), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.24, 0.24), (6.52, 1.32),
    tiny[解除标准 LoRA 幅度与方向变动的强耦合，更新轨迹\ 逼近全参微调；部署前直接合并为 $W'$ 保持*零推理开销*],
    bg: white, c: ink.lighten(25%), w: 0.75pt)

  // 右面板 TIES-Merging 三步参数空间专家合并（7.04 .. 14.18 cm）
  let rx = 7.04
  let rw = 7.14
  rect((rx, 0.06), (rx + rw, 6.42), radius: 0.12, stroke: 0.85pt + ink.lighten(25%), fill: white)
  content((rx + rw / 2, 6.08), anchor: "center", [*TIES 参数空间三步去冲突模型合并*])

  unit(draw, (rx + 0.22, 4.42), (rx + 2.34, 5.68),
    tiny[*多专家任务向量*\ $tau_k = theta_k - theta_"pre"$\ 代码 / 数学 / 对话],
    bg: grey, c: ink, w: 0.8pt)

  unit(draw, (rx + 2.66, 4.42), (rx + 4.76, 5.68),
    tiny[*1. 幅值修剪*\ 仅留前 $p%$ 幅值\ 微小扰动置 0],
    new: true, w: 0.85pt)
  line((rx + 2.34, 5.05), (rx + 2.66, 5.05), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (rx + 5.08, 4.42), (rx + rw - 0.22, 5.68),
    tiny[*2. 符号选举*\ 比较正负总和\ 定共识主符号],
    new: true, w: 0.85pt)
  line((rx + 4.76, 5.05), (rx + 5.08, 5.05), stroke: 0.8pt + accent, mark: arrow(accent))

  // 中间数值冲突消解对比框（拆成 3 行，单行绝不超宽）
  unit(draw, (rx + 0.22, 2.72), (rx + rw - 0.22, 4.04),
    tiny[*单坐标示例* 增量 $[+0.8, +0.6, -0.5]$，和 $+0.9$ 定主符号 $+1$\
      朴素算术平均得 $+0.30$（主特征被反向分量严重拉低）\
      *3. 同号不相交平均*仅合并同号项 $[+0.8, +0.6]$ 得 #strong[+0.70]],
    bg: warn.lighten(94%), c: warn, w: 0.8pt)
  line((rx + 6.00, 4.42), (rx + 6.00, 4.04), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (rx + 0.48, 1.56), (rx + rw - 0.48, 2.34),
    tiny[*合成多专长参数* $theta_"merged" = theta_"pre" + lambda dot overline(tau)_"TIES"$（零梯度训练）],
    bg: ok_c.lighten(90%), c: ok_c, w: 0.85pt)
  line((rx + rw / 2, 2.72), (rx + rw / 2, 2.34), stroke: 0.8pt + ok_c, mark: arrow(ok_c))

  unit(draw, (rx + 0.22, 0.24), (rx + rw - 0.22, 1.32),
    tiny[*互补稀疏路线 DARE* 以高概率 $p$ 随机丢弃微调增量坐标\ 并乘 $1 \/ (1 - p)$ 无偏重缩放，大幅降低多模型合并碰撞率],
    bg: white, c: ink.lighten(25%), w: 0.75pt)
})
