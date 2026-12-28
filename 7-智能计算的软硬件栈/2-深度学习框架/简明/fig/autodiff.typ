// stage 0 十亿参数到单一标量损失的不对称求导账本（n = 10^9, m = 1）与四种求导方法对比
// stage 1 L = 64 层网络上标准反向模式 O(L) 激活显存与分段检查点 k = 8 的 O(sqrt(L)) 权衡
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 1cm, {
    import draw: *
    // 左侧 1 x 10^9 扁平雅可比矩阵的前向列切分 vs 反向整行回传
    content((0.0, 4.48), anchor: "west", text(weight: "bold", fill: accent)[输入 $n = 10^9$ 维参数到输出 $m = 1$ 标量损失的雅可比矩阵 $J_L in RR^(1 times 10^9)$])

    // 画一条扁长的 1 x n 雅可比行向量示意
    rect((0.15, 2.80), (6.45, 3.70), radius: 0.08, stroke: 1.0pt + accent, fill: accent.lighten(90%))
    for i in range(9) {
      let x = 0.15 + i * 0.62
      if i > 0 and i < 8 { line((x, 2.80), (x, 3.70), stroke: 0.45pt + luma(175)) }
    }
    // 标出单列（前向模式一次只算一列）
    rect((0.77, 2.73), (1.39, 3.77), stroke: 1.1pt + warn, fill: warn.lighten(84%))
    content((0.46, 3.25), tiny[$(partial L) / (partial theta_1)$])
    content((1.08, 3.25), tiny[$(partial L) / (partial theta_2)$])
    content((3.55, 3.25), small[$dots.c$  共 $10^9$ 列偏导  $dots.c$])
    content((6.02, 3.25), tiny[$(partial L) / (partial theta_n)$])

    line((1.08, 2.70), (1.08, 2.15), stroke: 0.85pt + warn, mark: arrow(warn))
    unit(draw, (0.0, 0.85), (3.12, 2.10),
      align(center)[#text(size: 6.3pt, weight: "bold", fill: warn)[前向模式 JVP（$J v$）]\ #tiny[对偶数单遍只算 1 列]\ #tiny[求全梯度需 $10^9$ 遍前向]],
      bg: warn.lighten(94%), stroke-col: warn)

    line((6.45, 3.25), (6.80, 3.25), (6.80, 1.48), (6.48, 1.48), stroke: 0.95pt + accent, mark: arrow(accent))
    unit(draw, (3.36, 0.85), (6.48, 2.10),
      align(center)[#text(size: 6.3pt, weight: "bold", fill: accent)[反向模式 VJP（$u^top J$）]\ #tiny[伴随变量单遍算整行]\ #tiny[仅需 1 遍反向（约 2 倍前向）]],
      new: true)

    content((1.56, 0.50), anchor: "center", tiny[额外存储 $O(1)$，适合 $m >> n$])
    content((4.92, 0.50), anchor: "center", text(size: 5.8pt, fill: accent)[暂存 $O(L)$ 激活，适合 $n >> m$])

    // 右侧 其余求导路径的硬瓶颈与有限精度联合化简
    let rx = 7.20
    unit(draw, (rx, 3.18), (13.35, 4.28),
      align(center)[#small[数值有限差分（$(L(theta + epsilon e_i) - L(theta - epsilon e_i)) / (2 epsilon)$）]\ #tiny[需 $2 times 10^9$ 遍前向；截断与舍入误差相抵，单精度仅 $10^(-3)$ 精度]])
    unit(draw, (rx, 1.90), (13.35, 2.96),
      align(center)[#small[符号微分（代数公式树展开）]\ #tiny[共享中间子式被拆开重复复制，$L$ 层复合导数长度按 $O(2^L)$ 膨胀]])
    unit(draw, (rx, 0.48), (13.35, 1.70),
      align(center)[#text(size: 6.4pt, weight: "bold", fill: accent)[浮点稳定性与融合算子联合 VJP]\ #tiny[单精度 $z_i > 89$ 时 $e^(z_i)$ 上溢；平移 $tilde(z)_i = z_i - max z$ 联合交叉熵]\ #tiny[直接化简梯度为有界的 $(partial L) / (partial z_i) = p_i - y_i in [-1, 1]$]],
      new: true)
  })
} else {
  canvas(length: 1cm, {
    import draw: *
    content((0.0, 4.55), anchor: "west", text(weight: "bold", fill: accent)[64 层串行网络的激活显存开销，分段检查点取 $k = sqrt(L) = 8$ 将峰值压至四分之一])

    let x0 = 2.15
    let bw = 0.135
    // 第一行 标准反向模式 保存全部 64 层激活
    content((0.0, 3.55), anchor: "west", align(left)[#small[标准反向模式]\ #tiny[全部留存至反向]])
    for i in range(64) {
      let x = x0 + i * bw
      rect((x, 3.28), (x + 0.108, 3.82), fill: warn.lighten(55%), stroke: 0.25pt + warn)
    }
    content((x0 + 64 * bw + 0.15, 3.55), anchor: "west", text(size: 6.0pt, weight: "bold", fill: warn)[峰值 64 层 $O(L)$])

    // 第二行 分段检查点 仅留 8 个段起点 + 当前反向段内局部重算 8 层
    content((0.0, 2.15), anchor: "west", align(left)[#text(size: 6.5pt, weight: "bold", fill: accent)[分段激活重计算]\ #tiny[仅存每段起点 $k=8$]])
    for i in range(64) {
      let x = x0 + i * bw
      let is_ckpt = calc.rem(i, 8) == 0
      let in_active_seg = i >= 40 and i < 48
      let fc = if is_ckpt { accent } else if in_active_seg { accent.lighten(62%) } else { luma(245) }
      let sc = if is_ckpt or in_active_seg { accent } else { luma(200) }
      rect((x, 1.88), (x + 0.108, 2.42), fill: fc, stroke: 0.3pt + sc)
    }
    // 标出正在局部重算的第 6 段
    rect((x0 + 40 * bw - 0.03, 1.78), (x0 + 48 * bw + 0.01, 2.52), radius: 0.06,
      stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
    content((x0 + 44 * bw, 2.66), anchor: "south", text(size: 5.8pt, fill: accent)[反向退至该段时局部重算 8 层])
    content((x0 + 64 * bw + 0.15, 2.15), anchor: "west", text(size: 6.0pt, weight: "bold", fill: accent)[峰值 8+8=16 层])

    // 底部公式与算力收支汇总框
    unit(draw, (0.0, 0.35), (13.35, 1.35),
      align(center)[#small[分段重计算通用权衡（驻留激活上限 $ceil(L / k) + k$，取段长 $k approx sqrt(L)$ 时峰值激活显存降至 $2 sqrt(L) = O(sqrt(L))$）]\ #tiny[非检查点层仅重算一遍前向，总训练计算量从约 $3 L$（1 前向 + 2 反向）增至不到 $4 L$，多花不足三分之一算力换取平方根级显存]],
      new: true)
  })
}
