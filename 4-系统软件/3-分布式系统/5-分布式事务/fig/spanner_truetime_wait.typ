#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 7.2), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))
  content((8.3, 6.72), anchor: "center", text(weight: "medium")[TrueTime 有界误差区间与提交等待外部一致性时间轴])

  // Top hardware interval box
  boxnode(draw, (0.55, 5.35), (16.05, 6.28),
    small[GPS 与铷原子钟限定绝对真实时间必落在 `TT.now() = [earliest, latest]`（半宽 $epsilon$ 约 1 至 7 ms）],
    bg: white, stroke_col: accent)

  // Real physical timeline t_abs
  line((0.85, 1.35), (15.85, 1.35), stroke: 0.9pt + ink, mark: arrow(ink))
  content((15.05, 0.92), anchor: "center", small[物理真实时间 $t_"abs"$])

  // T1 chooses s1 >= latest at ta (x=2.6, interval [1.6, 3.6], s1=3.8)
  line((1.60, 4.55), (3.60, 4.55), stroke: 2.2pt + accent)
  circle((2.60, 4.55), radius: 0.08, fill: ink, stroke: none)
  circle((3.80, 4.55), radius: 0.10, fill: bad, stroke: none)
  content((2.70, 4.95), anchor: "center", small(text(fill: bad)[$T_1$ 选戳 $s_1 >= "latest"$]))
  line((3.80, 4.55), (3.80, 1.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((3.80, 0.92), anchor: "center", small(text(fill: bad)[$s_1$]))

  // Parallel Commit Wait (2 eps) and Paxos Replication bars (x: 2.60 .. 7.60)
  boxnode(draw, (4.00, 3.40), (8.60, 4.18),
    small(text(fill: bad)[提交等待窗口（约 $2 epsilon$）]), bg: bad.lighten(92%), stroke_col: bad)
  boxnode(draw, (4.00, 2.45), (8.60, 3.22),
    small(text(fill: accent)[跨机房 Paxos 复制并行重叠]), bg: accent.lighten(90%), stroke_col: accent)

  // T1 finishes wait at tb (x=8.85, interval [7.85, 9.85], earliest=7.85 > s1=3.80)
  line((7.85, 1.95), (9.85, 1.95), stroke: 2.2pt + okcol)
  circle((8.85, 1.95), radius: 0.09, fill: okcol, stroke: none)
  line((8.85, 2.45), (8.85, 1.35), stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"))
  content((8.85, 0.92), anchor: "center", small(text(fill: okcol)[$t_"commit"(T_1)$]))
  content((10.95, 1.95), anchor: "center", small(text(fill: okcol)[`earliest` $> s_1$ 放锁]))

  // T2 starts after T1 commits (tc x=12.40, interval [11.40, 13.40], s2=13.60)
  line((11.40, 4.25), (13.40, 4.25), stroke: 2.2pt + accent)
  circle((12.40, 4.25), radius: 0.08, fill: ink, stroke: none)
  circle((13.60, 4.25), radius: 0.10, fill: accent, stroke: none)
  content((13.30, 4.72), anchor: "center", small(text(fill: accent)[后发 $T_2$ 选 $s_2 >= "latest"$]))
  line((13.60, 4.25), (13.60, 1.35), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
  content((13.60, 0.92), anchor: "center", small(text(fill: accent)[$s_2$]))

  content((8.3, 0.36), anchor: "center", small[严格满足 $s_1 < t_"commit"(T_1) < t_"start"(T_2) <= s_2$，兑现全球外部一致性])
})
