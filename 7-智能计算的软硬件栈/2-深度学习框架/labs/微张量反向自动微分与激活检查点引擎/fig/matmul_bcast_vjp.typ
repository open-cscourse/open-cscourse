// Fig 2: MatMul (Y = XW) and broadcast-add (Z = Y + b) backward VJP dataflow.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Forward lane (top)
  rect((0, 3.35), (W, 5.75), radius: 0.12, stroke: 0.8pt + accent, fill: accent.lighten(97%))
  content((2.15, 5.42), anchor: "center", text(fill: accent)[*前向计算与最小缓存*])

  unit(draw, (0.35, 3.70), (2.45, 4.95),
    [*输入 `X`, `W`*\ #tiny[`(B, D)` 与 `(D, H)`]],
    bg: white, c: ink)

  unit(draw, (3.25, 3.70), (6.45, 4.95),
    [*矩阵乘法 `Y = X @ W`*\ #tiny[`2BDH` FLOPs；保存 `X, W`]],
    new: true, w: 0.9pt)

  unit(draw, (7.15, 3.70), (11.05, 4.95),
    [*广播偏置 `Z = Y + b`*\ #tiny[`(B, H) + (H,)`；`_saved = ()`]],
    bg: ok.lighten(92%), c: ok, w: 0.85pt)

  unit(draw, (11.75, 3.70), (13.85, 4.95),
    [*输出 `Z`*\ #tiny[形状 `(B, H)`]],
    bg: white, c: ink)

  line((2.45, 4.32), (3.25, 4.32), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.45, 4.32), (7.15, 4.32), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.05, 4.32), (11.75, 4.32), stroke: 0.85pt + accent, mark: arrow(accent))

  // Backward lane (bottom)
  rect((0, 0.35), (W, 2.95), radius: 0.12, stroke: 0.8pt + warn, fill: warn.lighten(97%))
  content((2.50, 2.62), anchor: "center", text(fill: warn)[*反向 VJP 与广播轴梯度规约*])

  unit(draw, (11.75, 0.72), (13.85, 2.12),
    [*上游梯度 `dZ`*\ #tiny[形状 `(B, H)`]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  unit(draw, (7.15, 0.72), (11.05, 2.12),
    [*偏置广播规约*\ #tiny[`dY = dZ` (原样透传)\ `db = sum_B(dZ)` -> `(H,)`]],
    bg: white, c: warn)

  unit(draw, (3.25, 0.72), (6.45, 2.12),
    [*矩阵乘反向 VJP*\ #tiny[`dX = dY @ W^T` (`2BDH`)\ `dW = X^T @ dY` (`2BDH`)]],
    bg: white, c: warn, w: 0.9pt)

  unit(draw, (0.35, 0.72), (2.45, 2.12),
    [*输出梯度*\ #tiny[`dX (B, D)`\ `dW (D, H)`]],
    bg: grey.lighten(35%), c: ink)

  line((11.75, 1.42), (11.05, 1.42), stroke: 0.85pt + warn, mark: arrow(warn))
  line((7.15, 1.42), (6.45, 1.42), stroke: 0.85pt + warn, mark: arrow(warn))
  line((3.25, 1.42), (2.45, 1.42), stroke: 0.85pt + warn, mark: arrow(warn))

  // Saved tensor link from forward MatMul to backward MatMul
  line((4.85, 3.70), (4.85, 2.12), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
  content((5.02, 3.15), anchor: "west", tiny(text(fill: accent)[*读取 `_saved = (X, W)`*]))
})
