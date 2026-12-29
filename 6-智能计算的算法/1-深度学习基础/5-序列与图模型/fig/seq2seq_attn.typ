// 6.1.5 编码解码器定长向量瓶颈转向动态软对齐注意力机制
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左栏 定长向量瓶颈 Seq2Seq (0 .. 7.00)
  rect((0, 0.15), (7.00, 7.65), radius: 0.14, fill: grey.lighten(45%), stroke: 0.8pt + ink.lighten(30%))
  content((3.50, 7.20), anchor: "center", small[*定长向量瓶颈编码解码器*])

  let exs = (0.35, 1.82, 3.29)
  for i in range(3) {
    let x = exs.at(i)
    let idx = i + 1
    box-node(draw, (x, 2.25), (x + 1.15, 2.95), tiny[$x_#idx$], bg: white)
    box-node(draw, (x, 3.60), (x + 1.15, 4.35), tiny[$h_#idx^"enc"$], hi: true)
    line((x + 0.58, 2.95), (x + 0.58, 3.60), stroke: 0.7pt + ink, mark: arrow(ink))
    if i < 2 {
      line((x + 1.15, 3.98), (exs.at(i + 1), 3.98), stroke: 0.75pt + accent, mark: arrow(accent))
    }
  }

  box-node(draw, (2.45, 5.15), (4.55, 5.95), tiny[*定长向量 $c$*], bg: bad.lighten(90%), c: bad, w: 0.9pt)
  line((3.86, 4.35), (3.50, 5.15), stroke: 0.85pt + bad, mark: arrow(bad))

  box-node(draw, (4.98, 5.15), (6.65, 5.95), tiny[$h_1^"dec" -> hat(y)_1$], bg: white)
  box-node(draw, (4.98, 3.60), (6.65, 4.35), tiny[$h_2^"dec" -> hat(y)_2$], bg: white)
  line((4.55, 5.55), (4.98, 5.55), stroke: 0.8pt + bad, mark: arrow(bad))
  line((5.82, 5.15), (5.82, 4.35), stroke: 0.75pt + ink, mark: arrow(ink))

  box-node(draw, (0.35, 0.38), (6.65, 1.82),
    align(center)[#tiny[变长源句挤压进单一定长末态 $c = h_(T_x)^"enc"$\
      长句句首早期语义被严重覆盖丢失]],
    bg: bad.lighten(93%), c: bad, w: 0.75pt)

  // 右栏 软对齐注意力动态寻址 (7.45 .. 17.50)
  rect((7.45, 0.15), (W, 7.65), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((12.48, 7.20), anchor: "center", small(text(fill: accent)[*动态软对齐注意力（Bahdanau / Luong）*]))

  let axs = (7.80, 9.58, 11.36, 13.14)
  let weights = ([0.08], [0.67], [0.19], [0.06])
  for i in range(4) {
    let x = axs.at(i)
    let idx = i + 1
    box-node(draw, (x, 2.25), (x + 1.44, 2.95), tiny[$h_#idx^"enc"$], hi: true)
    if i < 3 {
      line((x + 1.44, 2.60), (axs.at(i + 1), 2.60), stroke: 0.7pt + accent, mark: arrow(accent))
    }
    let is_peak = (i == 1)
    box-node(draw, (x, 3.55), (x + 1.44, 4.48),
      align(center)[#tiny[$alpha_(t,#idx)$]\ #tiny[*#weights.at(i)*]],
      bg: if is_peak { okc.lighten(86%) } else { grey.lighten(40%) },
      c: if is_peak { okc } else { ink.lighten(30%) },
      w: if is_peak { 0.9pt } else { 0.65pt })
    line((x + 0.72, 2.95), (x + 0.72, 3.55), stroke: 0.7pt + ink, mark: arrow(ink))
  }

  box-node(draw, (8.35, 5.25), (14.25, 6.12),
    small[*动态上下文 $c_t = sum_s alpha_(t,s) h_s^"enc"$*],
    bg: okc.lighten(90%), c: okc, w: 0.9pt)

  for i in range(4) {
    let x = axs.at(i) + 0.72
    let w_st = if i == 1 { 1.15pt + okc } else { 0.65pt + ink.lighten(35%) }
    line((x, 4.48), (11.30, 5.25), stroke: w_st, mark: arrow(if i == 1 { okc } else { ink.lighten(35%) }))
  }

  box-node(draw, (15.18, 3.45), (17.15, 4.55), align(center)[#tiny[查询状态]\ #small[*$h_t^"dec"$*]], bg: accent.lighten(88%), c: accent, w: 0.85pt)
  line((15.18, 4.00), (14.72, 4.00), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  content((16.12, 3.00), anchor: "center", tiny(text(fill: accent)[打分 $e_(t,s)$]))

  box-node(draw, (15.18, 5.25), (17.15, 6.12), small[*预测 $hat(y)_t$*], hi: true, w: 0.9pt)
  line((14.25, 5.68), (15.18, 5.68), stroke: 0.9pt + okc, mark: arrow(okc))
  line((16.16, 4.55), (16.16, 5.25), stroke: 0.85pt + accent, mark: arrow(accent))

  box-node(draw, (7.80, 0.38), (17.15, 1.82),
    align(center)[#tiny[保留全部源编码状态作记忆库，按相关性动态提取远距特征\
      跨序列梯度路径缩短至 $cal(O)(1)$，抽去循环骨架即通向自注意力]],
    hi: true, w: 0.75pt)
})
