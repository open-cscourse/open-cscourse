// 6.1.5 从定长上下文瓶颈 Seq2Seq 到软对齐注意力动态寻址的演进图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 左栏 定长上下文向量瓶颈 (0 .. 5.80)
  rect((0, 0.10), (5.80, 6.20), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink.lighten(30%))
  content((2.90, 5.85), anchor: "center", small[*早期定长瓶颈编码解码器（Seq2Seq）*])

  let exs = (0.28, 1.48, 2.68)
  for i in range(3) {
    let x = exs.at(i)
    let idx = i + 1
    unit(draw, (x, 1.75), (x + 0.94, 2.28), tiny[$x_#idx$], bg: white)
    unit(draw, (x, 2.82), (x + 0.94, 3.40), tiny[$h_#idx^"enc"$], new: true)
    line((x + 0.47, 2.28), (x + 0.47, 2.82), stroke: 0.7pt + ink, mark: arrow(ink))
    if i < 2 {
      line((x + 0.94, 3.11), (exs.at(i + 1), 3.11), stroke: 0.75pt + accent, mark: arrow(accent))
    }
  }

  unit(draw, (2.10, 4.05), (3.62, 4.65), tiny[*定长向量 $c$*], bg: warn.lighten(90%), c: warn, w: 0.9pt)
  line((3.15, 3.40), (2.86, 4.05), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (4.10, 4.05), (5.52, 4.65), tiny[$h_1^"dec" -> y_1$], bg: white)
  unit(draw, (4.10, 2.82), (5.52, 3.40), tiny[$h_2^"dec" -> y_2$], bg: white)
  line((3.62, 4.35), (4.10, 4.35), stroke: 0.8pt + warn, mark: arrow(warn))
  line((4.81, 4.05), (4.81, 3.40), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (0.25, 0.28), (5.55, 1.48),
    align(center)[#tiny[任意长度源句均须压缩进单一定长向量\
      $c = h_(T_x)^"enc"$，当源句超过数十词时\
      句首早期语义在末态被严重覆盖丢失]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  // 右栏 软对齐注意力动态寻址 (6.15 .. 14.08)
  rect((6.15, 0.10), (W, 6.20), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((10.12, 5.85), anchor: "center", small(text(fill: accent)[*软对齐注意力（Bahdanau / Luong）动态检索源序列记忆库*]))

  let axs = (6.45, 7.92, 9.39, 10.86)
  let weights = ([0.08], [0.67], [0.19], [0.06])
  for i in range(4) {
    let x = axs.at(i)
    let idx = i + 1
    unit(draw, (x, 1.75), (x + 1.16, 2.32), tiny[$h_#idx^"enc"$], new: true)
    if i < 3 {
      line((x + 1.16, 2.04), (axs.at(i + 1), 2.04), stroke: 0.7pt + accent, mark: arrow(accent))
    }
    let is_peak = (i == 1)
    unit(draw, (x, 2.85), (x + 1.16, 3.55),
      align(center)[#tiny[$alpha_(t,#idx)$]\ #tiny[*#weights.at(i)*]],
      bg: if is_peak { okc.lighten(86%) } else { grey.lighten(40%) },
      c: if is_peak { okc } else { ink.lighten(30%) },
      w: if is_peak { 0.9pt } else { 0.65pt })
    line((x + 0.58, 2.32), (x + 0.58, 2.85), stroke: 0.7pt + ink, mark: arrow(ink))
  }

  unit(draw, (7.05, 4.18), (11.65, 4.85),
    small[*动态上下文 $c_t = sum_s alpha_(t,s) h_s^"enc"$*],
    bg: okc.lighten(90%), c: okc, w: 0.9pt)

  for i in range(4) {
    let x = axs.at(i) + 0.58
    let w_st = if i == 1 { 1.15pt + okc } else { 0.65pt + ink.lighten(35%) }
    line((x, 3.55), (9.35, 4.18), stroke: w_st, mark: arrow(if i == 1 { okc } else { ink.lighten(35%) }))
  }

  unit(draw, (12.42, 2.75), (13.82, 3.65), align(center)[#tiny[解码状态]\ #small[*$h_t^"dec"$*]], bg: accent.lighten(88%), c: accent, w: 0.85pt)
  line((12.42, 3.20), (12.06, 3.20), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  content((12.95, 2.40), anchor: "center", tiny(text(fill: accent)[对齐打分 $e_(t,s)$]))

  unit(draw, (12.42, 4.18), (13.82, 4.85), small[*预测 $hat(y)_t$*], new: true, w: 0.9pt)
  line((11.65, 4.52), (12.42, 4.52), stroke: 0.9pt + okc, mark: arrow(okc))
  line((13.12, 3.65), (13.12, 4.18), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (6.45, 0.28), (13.82, 1.48),
    align(center)[#tiny[每步解码以 $h_t^"dec"$ 为查询动态加权提取源序列任意位置特征\
      将源端至目标端梯度回传路径缩短为 $cal(O)(1)$ 直连捷径\
      若进一步去除底层串行循环骨架即演进为 6.2.1 自注意力架构]],
    new: true, w: 0.75pt)
})
