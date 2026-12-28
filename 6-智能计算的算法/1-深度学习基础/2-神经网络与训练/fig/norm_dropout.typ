// 批归一化与层归一化的统计切片维度对比及倒数缩放随机失活（Inverted Dropout）双态机理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.92

  // 左半框：BatchNorm vs LayerNorm / RMSNorm 切片维度
  rect((0, 0.58), (7.15, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.58, 5.42), anchor: "center", text(fill: accent)[*批归一化与层归一化的统计维度对比*])

  // BatchNorm 小矩阵 (3 个样本行 x 4 个特征列): 突出单列跨样本统计
  rect((0.24, 2.35), (3.44, 5.05), radius: 0.08, fill: white, stroke: 0.75pt + ink.lighten(25%))
  content((1.84, 4.80), anchor: "center", tiny[*批归一化（BatchNorm）*])
  content((0.64, 4.42), anchor: "west", tiny[横列特征 $d$，纵行样本 $B$])
  for r in range(3) {
    for c in range(4) {
      let x0 = 0.68 + c * 0.58
      let y0 = 2.95 + r * 0.42
      let hi = (c == 1)
      rect((x0, y0), (x0 + 0.50, y0 + 0.34),
        fill: if hi { warn.lighten(80%) } else { grey.lighten(30%) },
        stroke: 0.65pt + (if hi { warn } else { ink.lighten(35%) }))
    }
  }
  content((1.84, 2.62), anchor: "center", tiny(text(fill: warn)[沿批维跨样本统计单特征]))

  // LayerNorm / RMSNorm 小矩阵: 突出单行单样本全特征统计
  rect((3.70, 2.35), (6.90, 5.05), radius: 0.08, fill: white, stroke: 0.75pt + accent)
  content((5.30, 4.80), anchor: "center", tiny[*层归一化 / RMSNorm*])
  content((4.08, 4.42), anchor: "west", tiny[单样本独立，无关批大小])
  for r in range(3) {
    for c in range(4) {
      let x0 = 4.14 + c * 0.58
      let y0 = 2.95 + r * 0.42
      let hi = (r == 1)
      rect((x0, y0), (x0 + 0.50, y0 + 0.34),
        fill: if hi { accent.lighten(75%) } else { grey.lighten(30%) },
        stroke: 0.65pt + (if hi { accent } else { ink.lighten(35%) }))
    }
  }
  content((5.30, 2.62), anchor: "center", tiny(text(fill: accent)[沿特征维在单样本内统计]))

  unit(draw, (0.24, 0.82), (6.90, 2.12),
    tiny[*训练与推理行为差异*\ BatchNorm 训练用当前批统计量并维护滑动平均，推理冻结统计量\ LayerNorm 训练推理计算一致；RMSNorm 省去减均值仅除均方根],
    bg: white, c: accent, w: 0.75pt)

  // 右半框：倒数缩放 Dropout 训练期与推理期期望对齐
  let rx = 7.46
  rect((rx, 0.58), (W, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((rx + 3.23, 5.42), anchor: "center", [*倒数缩放随机失活（Inverted Dropout）*])

  unit(draw, (rx + 0.24, 3.65), (W - 0.24, 5.05),
    tiny[*训练期（按失活概率 $p$ 置零并放大保留项）*\ 采样伯努利掩码 $m_j tilde "Bernoulli"(1 - p)$\ 输出 $tilde(a)_j = (m_j dot a_j) / (1 - p)$，打破神经元共适应],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (rx + 0.24, 2.22), (W - 0.24, 3.45),
    tiny[*推理期（关闭随机掩码，零额外算术开销）*\ 直接恒等直通 $tilde(a)_j = a_j$，隐式近似子网集成],
    new: true, w: 0.8pt)

  unit(draw, (rx + 0.24, 0.82), (W - 0.24, 2.02),
    tiny[*训练与推理期望严格一致*\ $EE[tilde(a)_j^("train")] = ((1 - p) dot a_j) / (1 - p) = a_j = tilde(a)_j^("eval")$],
    bg: white, c: ink, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[归一化层把激活约束在良态尺度以平滑损失曲面，倒数缩放随机失活在不增加推理开销下抑制过拟合])
})
