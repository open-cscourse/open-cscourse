// 6.1.5 LSTM 细胞状态加法传送带与三门控及 GRU 融合对照
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.8

  // 左侧主框 LSTM 记忆单元 (0.95 .. 12.15)
  rect((0.95, 0.15), (12.15, 7.65), radius: 0.16, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((6.55, 7.22), anchor: "center", small(text(fill: accent)[*LSTM 细胞状态加法传送带与三门控通路*]))

  // 顶部细胞状态传送带 (外部标签严格位于主框外侧)
  content((0.40, 5.95), anchor: "center", small[*$c_(t-1)$*])
  circle((2.75, 5.95), radius: 0.34, fill: bad.lighten(88%), stroke: 0.85pt + bad)
  content((2.75, 5.95), anchor: "center", small[$dot.o$])

  circle((7.10, 5.95), radius: 0.34, fill: okc.lighten(88%), stroke: 0.85pt + okc)
  content((7.10, 5.95), anchor: "center", small[$+$])

  line((0.78, 5.95), (2.41, 5.95), stroke: 1.15pt + okc, mark: arrow(okc))
  line((3.09, 5.95), (6.76, 5.95), stroke: 1.15pt + okc, mark: arrow(okc))
  line((7.44, 5.95), (12.38, 5.95), stroke: 1.15pt + okc, mark: arrow(okc))
  content((12.78, 5.95), anchor: "center", small[*$c_t$*])
  content((5.00, 6.52), anchor: "center", tiny(text(fill: okc)[线性加法主干 $(partial c_t) / (partial c_(t-1)) = "diag"(f_t)$]))

  // 底部拼接输入总线
  content((0.40, 1.32), anchor: "center", small[$h_(t-1)$])
  line((0.78, 1.32), (11.35, 1.32), stroke: 0.85pt + ink)
  content((1.80, 0.55), anchor: "center", small[$x_t$])
  line((1.80, 0.82), (1.80, 1.32), stroke: 0.85pt + ink, mark: arrow(ink))
  content((2.10, 0.92), anchor: "west", tiny[拼接输入 $[h_(t-1), x_t]$])

  // 四组门与候选框
  box-node(draw, (1.85, 2.20), (3.65, 3.25), align(center)[#small[$sigma$]\ #tiny[遗忘门 $f_t$]], bg: white, c: bad)
  box-node(draw, (4.20, 2.20), (6.00, 3.25), align(center)[#small[$sigma$]\ #tiny[输入门 $i_t$]], bg: white, c: accent)
  box-node(draw, (6.35, 2.20), (8.15, 3.25), align(center)[#small[$tanh$]\ #tiny[候选 $tilde(c)_t$]], bg: white, c: accent)
  box-node(draw, (8.65, 2.20), (10.45, 3.25), align(center)[#small[$sigma$]\ #tiny[输出门 $o_t$]], bg: white, c: accent)

  for gx in (2.75, 5.10, 7.25, 9.55) {
    line((gx, 1.32), (gx, 2.20), stroke: 0.75pt + ink, mark: arrow(ink))
  }

  line((2.75, 3.25), (2.75, 5.61), stroke: 0.85pt + bad, mark: arrow(bad))

  circle((7.10, 4.42), radius: 0.32, fill: accent.lighten(88%), stroke: 0.8pt + accent)
  content((7.10, 4.42), anchor: "center", small[$dot.o$])
  line((5.10, 3.25), (5.10, 4.42), (6.78, 4.42), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.25, 3.25), (7.25, 4.10), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.10, 4.74), (7.10, 5.61), stroke: 0.85pt + okc, mark: arrow(okc))

  box-node(draw, (10.35, 4.55), (11.75, 5.22), tiny[$tanh$], bg: white, c: ink)
  line((11.05, 5.95), (11.05, 5.22), stroke: 0.8pt + ink, mark: arrow(ink))

  circle((11.05, 3.65), radius: 0.32, fill: accent.lighten(88%), stroke: 0.8pt + accent)
  content((11.05, 3.65), anchor: "center", small[$dot.o$])
  line((11.05, 4.55), (11.05, 3.97), stroke: 0.8pt + ink, mark: arrow(ink))
  line((9.55, 3.25), (9.55, 3.65), (10.73, 3.65), stroke: 0.8pt + accent, mark: arrow(accent))

  line((11.37, 3.65), (12.38, 3.65), stroke: 1.0pt + accent, mark: arrow(accent))
  content((12.78, 3.65), anchor: "center", small[*$h_t$*])

  // 右侧 GRU 合并与单次 GEMM 融合 (13.45 .. 17.80)
  box-node(draw, (13.45, 4.15), (W, 7.65),
    align(center)[*GRU 双门精简*\ #v(2pt)
      #tiny[设更新门 $z_t$ 与重置门 $r_t$\
      $h_t = (1 - z_t) dot.o h_(t-1) + z_t dot.o tilde(h)_t$\
      单门联动历史保留与新写入\
      参数由 $4$ 组降为 $3$ 组]],
    bg: white, c: ink, w: 0.85pt)

  box-node(draw, (13.45, 0.15), (W, 3.75),
    align(center)[*单次矩阵乘融合*\ #v(2pt)
      #tiny[四门共享输入 $[h_(t-1), x_t]$\
      权重纵向拼成宽度 $4 d_h$ 矩阵\
      每步合并为单次 GEMM 核函数\
      提升算术强度并削减核启动]],
    hi: true, w: 0.85pt)
})
