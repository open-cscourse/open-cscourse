#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.4

  unit(draw, (0.0, 5.95), (W, 6.60), "", bg: accent.lighten(88%), c: accent, w: 0.75pt)
  content((1.4, 6.275), anchor: "center", tiny[优化阶段])
  content((6.3, 6.275), anchor: "center", tiny[稳态耗时对数瀑布])
  content((11.6, 6.275), anchor: "center", tiny[流量与强度])
  content((15.1, 6.275), anchor: "center", tiny[当前主导瓶颈])

  let bx0 = 2.85
  let blen(log_ms) = 0.40 + (log_ms - 1.0) * 1.05
  let x_slo = bx0 + blen(1.301)

  let rows = (
    (4.80, [V0 基线], 6.204, bad.lighten(45%),
      [1,600,000 ms (1x)], [指针追逐], [字节码分发与装箱对象]),
    (3.65, [V1 批处理], 4.125, gold.lighten(45%),
      [13,333 ms (120x)], [320 GB / 0.075], [临时数组占满单核带宽]),
    (2.50, [V2 代数化], 3.415, accent.lighten(48%),
      [2,600 ms (615x)], [64.1 GB / 0.25], [超三级缓存容量重读]),
    (1.35, [V3 分块化], 3.176, purple.lighten(58%),
      [1,500 ms (1,067x)], [0.736 GB / 21.8], [单累加器四拍依赖链]),
    (0.20, [V4 并行化], 1.161, okcol.lighten(45%),
      [14.5 ms (110,345x)], [0.736 GB / 21.8], [达峰值 73.7% 收官]),
  )

  for (y, stage_lbl, log_t, bcol, t_lbl, qi_lbl, bot_lbl) in rows {
    rect((0.0, y), (W, y + 0.98), radius: 0.09, fill: grey.lighten(65%), stroke: 0.55pt + grey.darken(15%))
    content((1.4, y + 0.49), anchor: "center", tiny(stage_lbl))

    let bw = blen(log_t)
    rect((bx0, y + 0.22), (bx0 + bw, y + 0.76), radius: 0.06, fill: bcol, stroke: 0.65pt + ink)
    if bw > 3.2 {
      content((bx0 + bw - 0.18, y + 0.49), anchor: "east", micro(t_lbl))
    } else {
      content((bx0 + bw + 0.18, y + 0.49), anchor: "west", micro(t_lbl))
    }

    content((11.6, y + 0.49), anchor: "center", micro(qi_lbl))
    unit(draw, (13.0, y + 0.14), (17.2, y + 0.84), micro(bot_lbl), bg: white, c: ink.lighten(35%), w: 0.65pt)
  }

  line((x_slo, 0.08), (x_slo, 5.90), stroke: (paint: bad, thickness: 0.95pt, dash: "dashed"))
  content((x_slo + 0.14, 0.18), anchor: "south-west", micro(text(fill: bad)[目标上限 20 ms]))
})
