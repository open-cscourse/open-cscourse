// 图 1: DAG forward tape & topological reverse VJP accumulation.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Top banner: forward tape & DAG
  rect((0, 2.75), (W, 6.15), radius: 0.12, stroke: 0.8pt + accent, fill: accent.lighten(97%))
  content((2.65, 5.80), anchor: "center", text(fill: accent)[*前向构图：记录 `_parents` 与 `_saved`*])

  unit(draw, (0.35, 3.85), (2.25, 4.95),
    [*输入 `x, W`*\ #tiny[叶节点]],
    bg: white, c: ink)

  unit(draw, (3.05, 3.85), (5.55, 4.95),
    [*共享节点 `s`*\ #tiny[`x @ W + b`]],
    new: true, w: 0.95pt)

  unit(draw, (6.50, 4.62), (9.05, 5.52),
    [*左分支 `l = ReLU(s)`*\ #tiny[`_saved = (s,)`]],
    bg: white, c: accent)

  unit(draw, (6.50, 3.02), (9.05, 3.92),
    [*右分支 `r = s * x`*\ #tiny[`_saved = (s, x)`]],
    bg: white, c: accent)

  unit(draw, (9.85, 3.85), (11.75, 4.95),
    [*汇合 `m`*\ #tiny[`(l + r) * s`]],
    bg: white, c: ink)

  unit(draw, (12.35, 3.85), (13.85, 4.95),
    [*标量 `L`*\ #tiny[`sum(m)`]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  // Forward edges (accent solid)
  line((2.25, 4.40), (3.05, 4.40), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.55, 4.62), (6.50, 5.07), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.55, 4.18), (6.50, 3.47), stroke: 0.85pt + accent, mark: arrow(accent))
  line((9.05, 5.07), (9.85, 4.62), stroke: 0.85pt + accent, mark: arrow(accent))
  line((9.05, 3.47), (9.85, 4.18), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.75, 4.40), (12.35, 4.40), stroke: 0.85pt + accent, mark: arrow(accent))

  // Reverse VJP arrows (warn dashed)
  line((12.35, 4.08), (11.75, 4.08), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((6.50, 4.82), (5.55, 4.40), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((6.50, 3.72), (5.55, 4.20), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((4.30, 3.25), anchor: "center", tiny(text(fill: warn)[*多路梯度 `+=` 累加*]))

  // Bottom box: topological reverse execution order
  rect((0, 0.25), (W, 2.45), radius: 0.12, stroke: 0.8pt + warn, fill: warn.lighten(97%))
  content((3.25, 2.15), anchor: "center", text(fill: warn)[*后序拓扑逆序 VJP：每节点仅访问 1 次*])

  let steps = (
    ("① `L`", "`dL = 1.0`"),
    ("② `m`", "反传至 `l, r, s`"),
    ("③ `r`", "累加 `s.grad`"),
    ("④ `l`", "累加 `s.grad`"),
    ("⑤ `s`", "归约并释 `_saved`"),
    ("⑥ `x, W`", "得最终梯度"),
  )
  for (i, st) in steps.enumerate() {
    let x0 = 0.28 + i * 2.31
    let x1 = x0 + 2.04
    let hi = i == 4
    unit(draw, (x0, 0.52), (x1, 1.80),
      [#text(size: 7.6pt, weight: "bold", eval(st.at(0), mode: "markup"))\ #tiny(eval(st.at(1), mode: "markup"))],
      bg: if hi { warn.lighten(90%) } else { white },
      c: if hi { warn } else { ink },
      w: if hi { 0.9pt } else { 0.7pt })
    if i < 5 {
      line((x1, 1.16), (x1 + 0.27, 1.16), stroke: 0.8pt + warn, mark: arrow(warn))
    }
  }
})
