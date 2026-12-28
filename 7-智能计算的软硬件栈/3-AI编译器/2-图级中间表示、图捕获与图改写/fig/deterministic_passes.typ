// 确定性图级优化遍（代数对消、CSE、DCE）与并行矩阵乘子图合并前后对照示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 6.56
  let gap = 0.96
  let W = 2 * pw + gap  // 14.08 cm

  // 左面板 优化前原始计算子图
  rect((0, 0.60), (pw, 5.86), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((pw / 2, 5.52), anchor: "center", text(fill: warn)[*改写前原始计算图（含多重冗余与拆分发射）*])

  unit(draw, (0.24, 4.28), (3.16, 5.18),
    tiny[*连续逆转置链*\ `Trans(Trans(X))`],
    bg: white, c: warn, w: 0.75pt)
  unit(draw, (3.40, 4.28), (6.32, 5.18),
    tiny[*悬挂死节点分支*\ `Mul(X, C)` 无消费者],
    bg: warn.lighten(90%), c: warn, w: 0.75pt)

  unit(draw, (0.24, 3.10), (3.16, 4.00),
    tiny[*重复子图分支 H1*\ `Add(X, Bias)`],
    bg: white, c: ink, w: 0.75pt)
  unit(draw, (3.40, 3.10), (6.32, 4.00),
    tiny[*重复子图分支 H2*\ `Add(X, Bias)`],
    bg: warn.lighten(90%), c: warn, w: 0.75pt)

  unit(draw, (0.24, 1.92), (3.16, 2.82),
    tiny[*独立矩阵乘 P1*\ `MatMul(H1, W1)`],
    bg: white, c: ink, w: 0.75pt)
  unit(draw, (3.40, 1.92), (6.32, 2.82),
    tiny[*独立矩阵乘 P2*\ `MatMul(H2, W2)`],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.50, 0.80), (6.06, 1.66),
    tiny[*下游汇聚输出* `Out = Add(P1, P2)`\ 共分开发射 2 次窄矩阵乘核函数],
    bg: white, c: ink, w: 0.75pt)

  // 中间转换箭头
  let xm1 = pw + 0.06
  let xm2 = pw + gap - 0.06
  line((xm1, 3.24), (xm2, 3.24), stroke: 1.0pt + accent, mark: arrow(accent))
  content((pw + gap / 2, 3.82), anchor: "center", align(center, tiny(text(fill: accent)[*多遍协同*\ 恒等化简\ CSE 与 DCE\ 子图合并\ 常量折叠])))

  // 右面板 多遍确定性优化后计算图
  let xr = pw + gap
  rect((xr, 0.60), (xr + pw, 5.86), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((xr + pw / 2, 5.52), anchor: "center", text(fill: accent)[*多遍确定性优化后（零冗余且合并矩阵乘）*])

  unit(draw, (xr + 0.28, 4.28), (xr + 6.28, 5.18),
    tiny[*代数恒等对消与反向活跃 DCE*\ 连续逆转置消去为 `X`，悬挂节点 `Mul` 被裁剪],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (xr + 0.28, 3.10), (xr + 6.28, 4.00),
    tiny[*公共子表达式消除与编译期权重折叠*\ 重复加法归并为 `H1`，常量权重预拼接为 `W12`],
    new: true, w: 0.8pt)

  unit(draw, (xr + 0.28, 1.92), (xr + 6.28, 2.82),
    tiny[*并行矩阵乘子图合并*\ `MatMul(H1, W12)` 一次算完并接零拷贝列切片],
    new: true, w: 0.8pt)

  unit(draw, (xr + 0.28, 0.80), (xr + 6.28, 1.66),
    tiny[*等价汇聚输出* `Out = Add(P1_view, P2_view)`\ 全程仅发射 1 次宽矩阵乘核函数],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[CSE 使两分支左输入合一以触发并行矩阵乘合并，常量折叠再将权重拼接提前至编译期完成])
})
