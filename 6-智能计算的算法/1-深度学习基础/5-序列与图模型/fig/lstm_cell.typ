// 6.1.5 LSTM 线性记忆细胞传送带与三门控数据通路及 GRU 对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 左侧主框 LSTM 记忆单元 (0.55 .. 9.50)
  rect((0.55, 0.15), (9.50, 6.15), radius: 0.14, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((5.02, 5.82), anchor: "center", small(text(fill: accent)[*LSTM 单元内部数据通路（顶部加性记忆传送带与三组控制门）*]))

  // 顶部细胞状态传送带 c_{t-1} -> (x) -> (+) -> c_t
  content((0.22, 4.78), anchor: "center", small[*$c_(t-1)$*])
  circle((2.40, 4.78), radius: 0.27, fill: warn.lighten(88%), stroke: 0.85pt + warn)
  content((2.40, 4.78), anchor: "center", small[$dot.o$])

  circle((5.62, 4.78), radius: 0.27, fill: okc.lighten(88%), stroke: 0.85pt + okc)
  content((5.62, 4.78), anchor: "center", small[$+$])

  line((0.50, 4.78), (2.13, 4.78), stroke: 1.15pt + okc, mark: arrow(okc))
  line((2.67, 4.78), (5.35, 4.78), stroke: 1.15pt + okc, mark: arrow(okc))
  line((5.89, 4.78), (9.65, 4.78), stroke: 1.15pt + okc, mark: arrow(okc))
  content((9.92, 4.78), anchor: "center", small[*$c_t$*])
  content((4.02, 5.26), anchor: "center", tiny(text(fill: okc)[受控恒等通路 $(partial c_t) / (partial c_(t-1)) = "diag"(f_t)$]))

  // 底部拼接输入总线 [h_{t-1}, x_t]
  content((0.22, 1.05), anchor: "center", small[$h_(t-1)$])
  line((0.52, 1.05), (8.95, 1.05), stroke: 0.85pt + ink)
  content((1.35, 0.42), anchor: "center", small[$x_t$])
  line((1.35, 0.65), (1.35, 1.05), stroke: 0.85pt + ink, mark: arrow(ink))
  content((1.55, 0.76), anchor: "west", tiny[拼接输入 $[h_(t-1), x_t]$])

  // 四个仿射与激活框 f_t, i_t, tilde(c)_t, o_t
  unit(draw, (1.75, 1.75), (3.05, 2.55), align(center)[#small[$sigma$]\ #tiny[遗忘门 $f_t$]], bg: white, c: warn)
  unit(draw, (3.58, 1.75), (4.88, 2.55), align(center)[#small[$sigma$]\ #tiny[输入门 $i_t$]], bg: white, c: accent)
  unit(draw, (5.08, 1.75), (6.38, 2.55), align(center)[#small[$tanh$]\ #tiny[候选 $tilde(c)_t$]], bg: white, c: accent)
  unit(draw, (6.85, 1.75), (8.15, 2.55), align(center)[#small[$sigma$]\ #tiny[输出门 $o_t$]], bg: white, c: accent)

  for gx in (2.40, 4.23, 5.73, 7.50) {
    line((gx, 1.05), (gx, 1.75), stroke: 0.75pt + ink, mark: arrow(ink))
  }

  line((2.40, 2.55), (2.40, 4.51), stroke: 0.8pt + warn, mark: arrow(warn))

  circle((5.62, 3.52), radius: 0.25, fill: accent.lighten(88%), stroke: 0.8pt + accent)
  content((5.62, 3.52), anchor: "center", small[$dot.o$])
  line((4.23, 2.55), (4.23, 3.52), (5.37, 3.52), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.73, 2.55), (5.73, 3.27), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.62, 3.77), (5.62, 4.51), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (8.18, 3.65), (9.20, 4.18), tiny[$tanh$], bg: white, c: ink)
  line((8.69, 4.78), (8.69, 4.18), stroke: 0.8pt + ink, mark: arrow(ink))

  circle((8.69, 2.88), radius: 0.25, fill: accent.lighten(88%), stroke: 0.8pt + accent)
  content((8.69, 2.88), anchor: "center", small[$dot.o$])
  line((8.69, 3.65), (8.69, 3.13), stroke: 0.8pt + ink, mark: arrow(ink))
  line((7.50, 2.55), (7.50, 2.88), (8.44, 2.88), stroke: 0.8pt + accent, mark: arrow(accent))

  line((8.94, 2.88), (9.65, 2.88), stroke: 1.0pt + accent, mark: arrow(accent))
  content((9.92, 2.88), anchor: "center", small[*$h_t$*])

  // 右侧 GRU 精简对照与算子融合框 (10.30 .. 14.08, 宽 3.78 cm)
  unit(draw, (10.30, 3.28), (W, 6.15),
    align(center)[*GRU 门控合并精简*\ #v(2pt)
      #tiny[取消独立状态 $c_t$，设 $z_t, r_t$ 双门\
      $h_t = (1 - z_t) dot.o h_(t-1) + z_t dot.o tilde(h)_t$\
      单门联动历史遗忘与新候选写入\
      参数量由 LSTM 的 $4$ 组降为 $3$ 组]],
    bg: white, c: ink, w: 0.85pt)

  unit(draw, (10.30, 0.15), (W, 2.95),
    align(center)[*系统级矩阵乘融合*\ #v(2pt)
      #tiny[四组门共享输入向量 $[h_(t-1), x_t]$\
      将四组权重拼接为宽度 $4 d_h$ 矩阵\
      合并为单次稠密矩阵乘运算\
      提升算术强度并减少核启动次数]],
    new: true, w: 0.85pt)
})
